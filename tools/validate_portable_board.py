#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline preflight for authored schema-2 board packages (not a Godot import test).

Checks binary integrity, top-level module dependencies, entity/content IDs,
asset closure and the embedded-primary payload profile. Rejects unsupported
external asset/derived variant profiles rather than claiming to validate them.
"""
from collections import defaultdict, Counter
from pathlib import Path
import argparse
import base64
import hashlib
import json
import math
import re
import struct

HEADER = struct.Struct('<8sIQ32s')
TYPES = dict(text_blocks='text', images='image', videos='video', audios='audio',
             pdf_blocks='pdf', formulas='formula', module_objects='module',
             note_portals='note_portal', strokes='stroke', shapes='shape',
             frames='frame', connectors='connector')
TOKEN = re.compile(r'!\[(graph|geometry|chart|timeline)\]\(notlight://\1/([0-9a-f]+)\)')


def require(condition, message):
    if not condition:
        raise ValueError(message)


def canonical_dependencies(document):
    versions = defaultdict(set)
    for module in document['content']['module_objects']:
        mid = module['module_id'].strip().lower()
        versions[mid].add(max(1, int(module.get('state_schema_version', 1))))
    return [{'module_id': mid, 'state_schema_versions': sorted(v)}
            for mid, v in sorted(versions.items())]


def validate_stereometry(state):
    require(state.get('version',1)==1, 'Invalid stereometry version')
    points, elements = state.get('points'), state.get('elements')
    require(isinstance(points,dict) and len(points)<=384 and isinstance(elements,list) and len(elements)<=640, 'Stereometry limits exceeded')
    def number(v): return type(v) in (int,float) and math.isfinite(v) and abs(v)<=100000
    for name,p in points.items():
        require(re.fullmatch(r'[A-Za-z0-9_]{1,16}',name) is not None, 'Invalid stereometry point ID')
        require(isinstance(p,list) and len(p)==3 and all(number(v) for v in p), 'Invalid XYZ')
    total=0
    for item in elements:
        require(isinstance(item,dict), 'Invalid stereometry element')
        kind, refs = item.get('kind'),item.get('refs')
        require(kind in ('segment','face','section') and isinstance(refs,list), 'Invalid stereometry primitive')
        require((len(refs)==2 if kind=='segment' else 3<=len(refs)<=64) and all(isinstance(r,str) and r in points for r in refs) and len(set(refs))==len(refs), 'Invalid stereometry references')
        total+=len(refs)
    require(total<=4096,'Stereometry reference budget')
    require(all(number(state.get(k,d)) for k,d in [('yaw',35),('pitch',25)]),'Invalid view angles')
    require(number(state.get('zoom',1)), 'Invalid stereometry zoom')
    names=state.get('point_names',{})
    require(isinstance(names,dict) and all(k in points and isinstance(v,str) for k,v in names.items()),'Invalid stereometry names')
    hidden=state.get('hidden_labels',[])
    require(isinstance(hidden,list) and len(hidden)<=384 and all(isinstance(r,str) and r in points for r in hidden),'Invalid hidden point IDs')


def validate_geometry(state):
    points = state['points']
    require(len(points) <= 64 and len(state['elements']) <= 96, 'Geometry limits exceeded')
    counts = {'midpoint': 2, 'projection': 3, 'intersection': 4, 'bisector': 3}
    for name, point in points.items():
        require(re.fullmatch(r'[A-Za-z0-9_]{1,16}', name) is not None, 'Invalid point ID')
        if isinstance(point, list):
            require(len(point) == 2 and all(isinstance(v, (int, float)) and math.isfinite(v) and abs(v) <= 100000 for v in point), 'Invalid coordinates')
        else:
            refs = point['refs']
            require(len(refs) == counts.get(point['kind'], 0) and all(r in points for r in refs), 'Invalid dependent point')
    counts = {'segment': 2, 'line': 2, 'ray': 2, 'circle': 2, 'arc': 3, 'sector': 3, 'angle': 3}
    for item in state['elements']:
        refs = item['refs']
        require(all(r in points for r in refs), 'Missing geometry point')
        require(3 <= len(refs) <= 64 if item['kind'] == 'polygon' else len(refs) == counts.get(item['kind'], 0), 'Invalid geometry primitive')


def validate_chart(state):
    require(isinstance(state, dict) and state.get('version', 1) == 1, 'Invalid chart version')
    kind = state.get('kind', 'bar')
    require(kind in {'bar','horizontal','line','area','pie','donut','scatter','radar','stack','histogram','box','heatmap'}, 'Invalid chart kind')
    labels, series = state.get('labels'), state.get('series')
    require(isinstance(labels, list) and 1 <= len(labels) <= 120 and all(isinstance(x, str) for x in labels), 'Invalid chart labels')
    require(isinstance(series, list) and 1 <= len(series) <= 8, 'Invalid chart series')
    for item in series:
        require(isinstance(item, dict) and isinstance(item.get('values'), list) and len(item['values']) == len(labels), 'Chart series length mismatch')
        require(all(type(v) in (int,float) and math.isfinite(v) and abs(v)<=1e12 for v in item['values']), 'Invalid chart numeric value')
    if kind in {'pie','donut','radar'}:
        if kind in {'pie','donut'}: require(len(labels)<=8, 'Too many pie categories')
        if kind=='radar': require(len(labels)>=3, 'Too few radar categories')
        values = [v for item in (series if kind=='radar' else series[:1]) for v in item['values']]
        require(min(values)>=0 and sum(values)>0, 'Invalid radial chart values')
    if kind=='scatter':
        try: xs = [float(x) for x in labels]
        except (ValueError,TypeError): raise ValueError('Scatter X must be numeric')
        require(all(math.isfinite(x) and abs(x)<=1e12 for x in xs), 'Invalid scatter X')
    bins=state.get('bins',8)
    require(type(bins) in (int,float) and math.isfinite(bins), 'Invalid histogram bin count')


def validate_timeline(state):
    require(isinstance(state,dict) and state.get('version',1)==1,'Invalid timeline version')
    require(state.get('orientation','horizontal') in ('horizontal','vertical'),'Invalid timeline orientation')
    require(state.get('mode','scroll') in ('scroll','fit'),'Invalid timeline viewport')
    require(state.get('spacing','even') in ('even','chronological'),'Invalid timeline spacing')
    tracks,events=state.get('tracks',['Timeline']),state.get('events',[])
    require(isinstance(tracks,list) and 1<=len(tracks)<=6 and all(isinstance(t,str) and len(t)<=48 for t in tracks),'Invalid timeline tracks')
    require(isinstance(events,list) and len(events)<=64,'Invalid timeline events')
    require(len(json.dumps(state,ensure_ascii=False,separators=(',',':')).encode())<=120000,'Oversized timeline')
    for key,lo,hi in [('card_width',180,520),('card_height',130,460),('gap',12,100),('time_scale',.25,4),('visible_cards',1,6),('viewport_length',320,2600),('viewport_cross',240,1800)]:
        if key in state: require(type(state[key]) in (int,float) and math.isfinite(state[key]) and lo<=state[key]<=hi,'Invalid timeline '+key)
    for i,e in enumerate(events):
        require(isinstance(e,dict),'Invalid event')
        t,end=e.get('time',i),e.get('end',e.get('time',i))
        require(all(type(v) in (int,float) and math.isfinite(v) and abs(v)<=1e9 for v in (t,end)) and end>=t,'Invalid timeline period')
        require(type(e.get('track',0)) is int and 0<=e.get('track',0)<len(tracks),'Invalid timeline track')
        for key,limit in [('title',100),('date',72),('body',520)]: require(isinstance(e.get(key,''),str) and len(e.get(key,''))<=limit,'Invalid event '+key)
        blocks=e.get('blocks',[])
        require(isinstance(blocks,list) and len(blocks)<=3,'Invalid timeline blocks')
        for block in blocks:
            require(isinstance(block,dict) and block.get('kind') in ('text','chart','graph','geometry','shape','rich-document','rich-table'),'Invalid timeline block')
            kind=block['kind']
            if kind=='text': require(isinstance(block.get('text'),str) and len(block['text'])<=240,'Invalid text block')
            elif kind in ('rich-document','rich-table'):
                require(isinstance(block.get('source'),str) and 0<len(block['source'])<=1600 and 'notlight://' not in block['source'],'Invalid timeline Markdown')
            else:
                require(isinstance(block.get('state'),dict),'Invalid visual state')
                if kind=='chart': validate_chart(block['state'])
                if kind=='geometry': validate_geometry(block['state'])
                if kind=='graph': require(isinstance(block['state'].get('expression'),str) and 0<len(block['state']['expression'])<=384,'Invalid timeline graph')
                if kind=='shape': require(block['state'].get('kind') in ('rectangle','square','rounded','ellipse','circle','triangle','diamond','polygon','star','line','arrow'),'Invalid timeline shape')


def validate_chess(state):
    require(isinstance(state.get('fen'), str), 'Missing chess FEN')
    parts = state['fen'].split()
    require(len(parts) == 6 and len(state['fen']) <= 160, 'Malformed FEN')
    ranks = parts[0].split('/')
    require(len(ranks) == 8, 'FEN requires eight ranks')
    for rank in ranks:
        require(all(c in '12345678PNBRQKpnbrqk' for c in rank), 'Invalid FEN piece')
        require(sum(int(c) if c.isdigit() else 1 for c in rank) == 8, 'Invalid FEN rank')
        require(not any(a.isdigit() and b.isdigit() for a,b in zip(rank,rank[1:])), 'Adjacent FEN digits')
    require(parts[1] in ('w','b'), 'Invalid FEN turn')
    require(parts[2] == '-' or parts[2] == ''.join(c for c in 'KQkq' if c in parts[2]), 'Invalid FEN castling')
    require(parts[3] == '-' or len(parts[3]) == 2 and parts[3][0] in 'abcdefgh' and parts[3][1] in '36', 'Invalid FEN en passant')
    require(all(v.isascii() and v.isdecimal() and len(v)<=9 for v in parts[4:]) and int(parts[5]) >= 1, 'Invalid FEN counters')
    require(state.get('orientation','white') in ('white','black'), 'Invalid chess orientation')


def validate_document(doc):
    require(doc['schema'] == 'notlight.board' and doc['schema_version'] == 13, 'Unsupported document schema')
    entities = doc['core']['entities']
    ids = {e['id']: e for e in entities}
    require(len(ids) == len(entities), 'Duplicate entity ID')
    require(all(isinstance(i, str) and i.isdecimal() and int(i) > 0 for i in ids), 'Invalid entity ID')
    require(int(doc['runtime']['next_entity_id']) > max(map(int, ids), default=0), 'Invalid next entity ID')
    for e in entities:
        require(all(math.isfinite(e['position'][axis]) and math.isfinite(e['size'][axis]) and e['size'][axis] > 0 for axis in ('x', 'y')), 'Invalid transform')
    seen, assets, counts = set(), set(), Counter()
    for key, typ in TYPES.items():
        for record in doc['content'][key]:
            eid = record['entity_id']
            require(eid in ids and eid not in seen and ids[eid]['type'] == typ, f'Mismatched content record: {key}/{eid}')
            seen.add(eid)
            counts[typ] += 1
            if record.get('asset_id'):
                assets.add(record['asset_id'])
            assets.update(record.get('asset_ids', []))
            assets.update(record.get('workspace_tabs', []))
            if typ == 'connector':
                require(record['source_entity_id'] in ids and record['target_entity_id'] in ids, 'Connector endpoint missing')
            if typ != 'module':
                continue
            mid, state = record['module_id'], record['instance_state']
            require(isinstance(state, dict) and int(record['state_schema_version']) > 0, 'Invalid module state')
            counts[mid] += 1
            if mid == 'notlight.native.chess':
                require(record['state_schema_version']==1,'Unsupported chess schema')
                validate_chess(state)
            if mid == 'notlight.native.stereometry':
                require(record['state_schema_version']==1,'Unsupported stereometry schema')
                validate_stereometry(state)
            if mid == 'notlight.geometry':
                validate_geometry(state)
            if mid == 'notlight.timeline':
                require(record['state_schema_version']==1,'Unsupported timeline schema')
                validate_timeline(state)
            if mid == 'notlight.chart':
                require(record['state_schema_version']==1,'Unsupported chart schema')
                validate_chart(state)
            if mid == 'notlight.embedded_board':
                nested_counts, nested_assets = validate_document(state['document'])
                counts.update(nested_counts)
                assets.update(nested_assets)
                preview = state.get('preview', [])
                require(all(len(chunk) <= 48000 for chunk in preview), 'Oversized preview chunk')
                raw = base64.b64decode(''.join(preview), validate=True)
                require(len(raw) <= 196608 and (not raw or raw.startswith(b'\x89PNG\r\n\x1a\n')), 'Invalid preview PNG')
            if mid in ('notlight.rich-document', 'notlight.rich-table'):
                require(len(state['source']) <= 24000, 'Rich source too large')
                for kind, token in TOKEN.findall(state['source']):
                    require(len(token) <= (16000 if kind in ('geometry','chart','timeline') else 4096), 'Oversized visual token')
                    embedded = json.loads(bytes.fromhex(token))
                    if kind == 'geometry':
                        validate_geometry(embedded)
                    if kind == 'chart':
                        validate_chart(embedded)
                    if kind == 'timeline':
                        validate_timeline(embedded)
                    counts['embedded_' + kind] += 1
    require(seen == set(ids), 'Entity without content record')
    return counts, assets


def inspect_package(path):
    data = Path(path).read_bytes()
    magic, version, size, digest = HEADER.unpack_from(data)
    require(magic == b'NLTPKG01' and version == 1, 'Invalid package header')
    require(0 < size <= 64 * 1024 * 1024 and len(data) >= HEADER.size + size, 'Invalid manifest length')
    raw = data[HEADER.size:HEADER.size + size]
    require(hashlib.sha256(raw).digest() == digest, 'Manifest SHA-256 mismatch')
    manifest = json.loads(raw)
    require(manifest['schema'] == 'notlight.portable_package' and manifest['schema_version'] == 2 and manifest['container_version'] == 1 and manifest['package_type'] == 'board', 'Unsupported package schema')
    board = manifest['board']
    expected = canonical_dependencies(board['document'])
    require(board['module_dependencies'] == expected, 'The module dependency list does not match the board’s canonical data')
    counts, refs = validate_document(board['document'])
    policy = board['resource_policy']
    require(policy['mode'] == 'all' and not policy.get('omitted_note_ids') and not policy.get('note_embed_asset_ids'), 'Unsupported resource profile')
    require(not board['stroke_payload_key'] and not counts['stroke'], 'Stroke sidecar not supported by this preflight')
    descriptors = {}
    offset = HEADER.size + size
    for p in manifest['payloads']:
        require(p['key'] not in descriptors and isinstance(p['byte_size'], int) and p['byte_size'] >= 0, 'Invalid payload descriptor')
        blob = data[offset:offset + p['byte_size']]
        require(len(blob) == p['byte_size'] and hashlib.sha256(blob).hexdigest() == p['sha256'], f'Payload mismatch: {p["key"]}')
        descriptors[p['key']] = p
        offset += len(blob)
    require(offset == len(data), 'Trailing or missing bytes')
    actual_assets, bound = set(), set()
    for entry in manifest['assets']:
        require(entry['embedded'] and len(entry['blobs']) == 1, 'Unsupported asset profile')
        rec, binding = entry['record'], entry['blobs'][0]
        require(rec['id'] not in actual_assets, 'Duplicate asset ID')
        actual_assets.add(rec['id'])
        sha, ext = rec['hash_sha256'], rec['extension']
        key = f'blob_{sha}_{ext or "raw"}'
        rel = f'blobs/{sha[:2]}/{sha[2:4]}/{sha}' + ('.' + ext if ext else '')
        require(rec['blob_relpath'] == binding['source_relpath'] == rel and binding['payload_key'] == key and key in descriptors, 'Invalid blob binding')
        require(rec['byte_size'] == binding['byte_size'] == descriptors[key]['byte_size'] and sha == binding['hash_sha256'] == descriptors[key]['sha256'], 'Blob descriptor mismatch')
        bound.add(key)
    require(actual_assets == refs, 'Asset closure mismatch')
    require(bound == set(descriptors), 'Unreferenced binary part')
    return {'counts': dict(counts), 'assets': len(actual_assets), 'module_dependencies': expected}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('paths', nargs='+', type=Path)
    args = parser.parse_args()
    for path in args.paths:
        print(path.name, json.dumps(inspect_package(path), ensure_ascii=False))
