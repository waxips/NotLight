#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Opt-in namespace migration of YOUR v40_90 native clipboard/exported boards.
Never run on third-party module data. Input is not overwritten. Use a new output.
The state shape is a sanity check, not proof of module origin.
"""
from pathlib import Path
import argparse
import hashlib
import json
from validate_portable_board import HEADER, canonical_dependencies, validate_stereometry

OLD='notlight.stereometry'
NEW='notlight.native.stereometry'


def migrate_record(record, state_key):
    if record.get('module_id') != OLD:
        return 0
    state=record.get(state_key)
    if not isinstance(state,dict) or not state.get('points'):
        return 0
    try:
        validate_stereometry(state)
    except (ValueError,TypeError,KeyError):
        return 0
    record['module_id']=NEW
    return 1


def migrate_document(doc):
    count=0
    if doc.get('schema')!='notlight.board' or doc.get('schema_version')!=13:
        raise ValueError('Unsupported board document')
    for record in doc['content']['module_objects']:
        if record.get('state_schema_version')==1:
            count+=migrate_record(record,'instance_state')
        if record.get('module_id')=='notlight.embedded_board':
            count+=migrate_document(record['instance_state']['document'])
    return count


def migrate_json(value):
    if isinstance(value,list):
        return sum(migrate_json(v) for v in value)
    if not isinstance(value,dict):
        return 0
    if value.get('schema')=='notlight.object' and value.get('version')==1:
        return migrate_record(value,'state')
    if value.get('schema')=='notlight.objects' and value.get('version')==1:
        return migrate_json(value['objects'])
    if value.get('schema')=='notlight.board':
        return migrate_document(value)
    return 0


def migrate_bytes(data):
    if data.startswith(b'NLTPKG01'):
        magic,version,size,digest=HEADER.unpack_from(data)
        if version!=1 or not 0<size<=64*1024*1024 or len(data)<HEADER.size+size:
            raise ValueError('Invalid package header')
        raw=data[HEADER.size:HEADER.size+size]
        if hashlib.sha256(raw).digest()!=digest:
            raise ValueError('Manifest checksum mismatch')
        manifest=json.loads(raw)
        if (manifest.get('schema'),manifest.get('schema_version'),manifest.get('container_version'),manifest.get('package_type'))!=('notlight.portable_package',2,1,'board'):
            raise ValueError('Unsupported portable package')
        payload=data[HEADER.size+size:]
        offset=0
        for desc in manifest['payloads']:
            length=desc['byte_size']
            if not isinstance(length,int) or length<0:
                raise ValueError('Invalid payload length')
            chunk=payload[offset:offset+length]
            if len(chunk)!=length or hashlib.sha256(chunk).hexdigest()!=desc['sha256']:
                raise ValueError('Payload checksum mismatch')
            offset+=length
        if offset!=len(payload):
            raise ValueError('Invalid payload tail')
        board=manifest['board']
        if board['module_dependencies']!=canonical_dependencies(board['document']):
            raise ValueError('Source dependencies are not canonical')
        count=migrate_document(board['document'])
        board['module_dependencies']=canonical_dependencies(board['document'])
        encoded=json.dumps(manifest,ensure_ascii=False,separators=(',',':'),allow_nan=False).encode('utf-8')
        return HEADER.pack(magic,version,len(encoded),hashlib.sha256(encoded).digest())+encoded+payload,count
    value=json.loads(data.decode('utf-8-sig'))
    count=migrate_json(value)
    return (json.dumps(value,ensure_ascii=False,indent=2,allow_nan=False)+'\n').encode('utf-8'),count


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('input',type=Path)
    parser.add_argument('output',type=Path)
    parser.add_argument('--confirm-native-v40-90',action='store_true',help='Confirm these old IDs belong to native v40_90 objects, not the experimental module')
    args=parser.parse_args()
    if not args.confirm_native_v40_90:
        parser.error('Explicit --confirm-native-v40-90 required. Do not migrate mixed/unknown module data.')
    if args.input.resolve()==args.output.resolve() or args.output.exists():
        parser.error('Choose a new output path')
    data,count=migrate_bytes(args.input.read_bytes())
    if count==0:
        parser.error('No matching v40_90 native records found. No output written.')
    args.output.write_bytes(data)
    print(f'Migrated {count} record(s); original untouched.')

if __name__=='__main__': main()
