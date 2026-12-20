# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightChartRenderer
extends RefCounted

static func label(canvas: CanvasItem, at: Vector2, value: String, size: int, color: Color, width: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if width<2: return
	var font: Font = ThemeDB.fallback_font
	var text: String = value.replace("\n"," ")
	if font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width:
		while text.length()>1 and font.get_string_size(text+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width: text=text.left(-1)
		text+="…"
	canvas.draw_string(font,at,text,align,width,size,color)

static func color_of(series: Dictionary) -> Color:
	return Color.from_string(series.get("color","237f52ff"),Color("237f52"))

static func draw(canvas: CanvasItem, rect: Rect2, state: Dictionary) -> void:
	var surface: Color = NotLightTheme.semantic_color("surface")
	var muted: Color = NotLightTheme.semantic_color("text_muted")
	var fg: Color = NotLightTheme.semantic_color("text")
	var border: Color = NotLightTheme.semantic_color("border_strong")
	NotLightVisualRenderer.rounded_card(canvas,rect,surface,border,minf(rect.size.x,rect.size.y)*0.028)
	if rect.size.x<60 or rect.size.y<44 or not NotLightChartModel.problem(state).is_empty(): return
	var u: float = minf(rect.size.x/560.0,rect.size.y/400.0)
	var fs: int = clampi(roundi(14*u),6,80)
	var kind: String = state["kind"]
	var series: Array = state["series"]
	var labels: Array = state["labels"]
	var title: String = state["title"]
	if not title.is_empty(): label(canvas,rect.position+Vector2(12,27)*u,title,clampi(roundi(19*u),8,100),fg,rect.size.x-24*u)
	var top: float = (42.0 if not title.is_empty() else 16.0)*u
	if not str(state["y_label"]).is_empty(): top+=16*u
	var show_legend: bool = state["legend"] and kind not in ["heatmap","box","histogram"]
	var legend_height: float = 35*u if show_legend else 0.0
	var bottom: float = (62.0 if not str(state["x_label"]).is_empty() else 40.0)*u + legend_height
	var left: float = (100.0 if kind in ["horizontal","heatmap"] else 64.0)*u
	var plot: Rect2 = Rect2(rect.position+Vector2(left,top),(rect.size-Vector2(left+22*u,top+bottom)).max(Vector2.ONE))
	if kind in ["pie","donut","radar"]:
		_radial(canvas,plot,state,u,fs,fg,muted,border,surface)
	elif kind=="heatmap":
		_heatmap(canvas,plot,state,u,fs,muted)
	else:
		_cartesian(canvas,plot,state,u,fs,fg,muted,border)
	if not str(state["x_label"]).is_empty() and kind not in ["pie","donut","radar"]:
		label(canvas,Vector2(plot.position.x,rect.end.y-legend_height-9*u),state["x_label"],fs,muted,plot.size.x)
	if not str(state["y_label"]).is_empty() and kind not in ["pie","donut","radar"]:
		label(canvas,Vector2(rect.position.x+4*u,plot.position.y-5*u),state["y_label"],fs,muted,rect.size.x-8*u,HORIZONTAL_ALIGNMENT_LEFT)
	if show_legend:
		var names: Array = labels if kind in ["pie","donut"] else series.map(func(s: Dictionary) -> String: return s["name"])
		var n: int = mini(names.size(),8)
		var cols: int = mini(n,4)
		var cell: float = (rect.size.x-20*u)/cols
		for i: int in range(n):
			var pos: Vector2 = rect.position+Vector2(10*u+(i%cols)*cell,rect.size.y-legend_height+floorf(float(i)/cols)*15*u)
			var c: Color = NotLightChartModel.slice_color(state,i) if kind in ["pie","donut"] else color_of(series[i])
			canvas.draw_rect(Rect2(pos+Vector2(0,3*u),Vector2.ONE*9*u),c)
			label(canvas,pos+Vector2(13*u,12*u),str(names[i]),fs,muted,cell-16*u,HORIZONTAL_ALIGNMENT_LEFT)

static func _cartesian(canvas: CanvasItem, p: Rect2, s: Dictionary, u: float, fs: int, fg: Color, muted: Color, border: Color) -> void:
	var kind: String = s["kind"]
	var series: Array = s["series"]
	var labels: Array = s["labels"]
	if kind=="histogram":
		var hist: Dictionary = NotLightChartModel.histogram(series[0]["values"],s["bins"])
		labels=hist["labels"]; series=[{"name":series[0]["name"],"color":series[0]["color"],"values":hist["values"]}]
	var n: int = labels.size()
	var low: float = 0.0
	var high: float = 0.0
	for item: Dictionary in series:
		for v: float in item["values"]: low=minf(low,v); high=maxf(high,v)
	if kind=="stack":
		for i: int in range(n):
			var positive: float = 0.0; var negative: float = 0.0
			for item: Dictionary in series:
				var v: float = item["values"][i]
				positive+=maxf(v,0); negative+=minf(v,0)
			high=maxf(high,positive); low=minf(low,negative)
	if high==low: high=low+1.0
	var span: float = high-low
	var horizontal: bool = kind=="horizontal"
	var axis: Callable = func(v: float) -> float: return p.position.x+(v-low)/span*p.size.x if horizontal else p.end.y-(v-low)/span*p.size.y
	var zero: float = axis.call(0.0)
	canvas.draw_rect(p,NotLightTheme.semantic_color("surface_alt"))
	for i: int in range(6):
		var v: float = low+span*i/5.0
		var c: float = axis.call(v)
		if horizontal:
			if s["grid"]: canvas.draw_line(Vector2(c,p.position.y),Vector2(c,p.end.y),Color(border,0.55),maxf(0.5,u))
			label(canvas,Vector2(c-25*u,p.end.y+17*u),NotLightChartModel.number(v),fs,muted,50*u)
		else:
			if s["grid"]: canvas.draw_line(Vector2(p.position.x,c),Vector2(p.end.x,c),Color(border,0.55),maxf(0.5,u))
			label(canvas,Vector2(p.position.x-60*u,c+4*u),NotLightChartModel.number(v),fs,muted,54*u,HORIZONTAL_ALIGNMENT_RIGHT)
	if horizontal: canvas.draw_line(Vector2(zero,p.position.y),Vector2(zero,p.end.y),muted,maxf(0.5,u))
	else: canvas.draw_line(Vector2(p.position.x,zero),Vector2(p.end.x,zero),muted,maxf(0.5,u))
	if kind=="box":
		var cell: float = p.size.x/series.size()
		for j: int in range(series.size()):
			var item: Dictionary = series[j]
			var vals: Array = item["values"]
			var x: float = p.position.x+(j+0.5)*cell
			var q1: float = axis.call(NotLightChartModel.quantile(vals,0.25)); var q2: float = axis.call(NotLightChartModel.quantile(vals,0.5)); var q3: float = axis.call(NotLightChartModel.quantile(vals,0.75))
			var a: float = axis.call(vals.min()); var b: float = axis.call(vals.max()); var c: Color = color_of(item)
			canvas.draw_line(Vector2(x,a),Vector2(x,b),c,2*u,true)
			for y: float in [a,b]: canvas.draw_line(Vector2(x-cell*0.15,y),Vector2(x+cell*0.15,y),c,2*u,true)
			var box: Rect2 = Rect2(x-cell*0.25,q3,cell*0.5,maxf(u,q1-q3))
			canvas.draw_rect(box,c.lerp(NotLightTheme.semantic_color("surface"),0.7)); canvas.draw_rect(box,c,false,2*u)
			canvas.draw_line(Vector2(box.position.x,q2),Vector2(box.end.x,q2),c,2*u,true)
			label(canvas,Vector2(x-cell*0.5,p.end.y+18*u),item["name"],fs,muted,cell)
		return
	var cell: float = (p.size.y if horizontal else p.size.x)/n
	var stride: int = maxi(1,ceili(n/(maxf(1.0,(p.size.y if horizontal else p.size.x)/(52*u)))))
	if kind=="scatter":
		var xs: Array[float] = []
		for text: String in labels: xs.append(text.to_float())
		var xlo: float = xs.min(); var xhi: float = xs.max()
		if xlo==xhi:
			var pad: float=maxf(0.5,absf(xlo)*0.000001)
			xlo-=pad; xhi+=pad
		for i: int in range(6):
			var x: float = p.position.x+p.size.x*i/5.0
			label(canvas,Vector2(x-28*u,p.end.y+18*u),NotLightChartModel.number(lerpf(xlo,xhi,i/5.0)),fs,muted,56*u)
		for item: Dictionary in series:
			for i: int in range(n):
				var point: Vector2=Vector2(p.position.x+(xs[i]-xlo)/(xhi-xlo)*p.size.x,axis.call(item["values"][i]))
				canvas.draw_circle(point,3.6*u,color_of(item),true,-1,true)
				if s["values"] and n*series.size()<=24: label(canvas,point+Vector2(-30,-7)*u,NotLightChartModel.number(item["values"][i]),fs,fg,60*u)
		return
	for i: int in range(n):
		if i%stride!=0: continue
		if horizontal: label(canvas,Vector2(p.position.x-98*u,p.position.y+(i+0.5)*cell+4*u),labels[i],fs,muted,93*u,HORIZONTAL_ALIGNMENT_RIGHT)
		else: label(canvas,Vector2(p.position.x+i*cell,p.end.y+18*u),labels[i],fs,muted,cell*stride)
	if kind in ["line","area"]:
		for item: Dictionary in series:
			var points: PackedVector2Array = []
			var c: Color = color_of(item)
			for i: int in range(n): points.append(Vector2(p.position.x+(i+0.5)*cell,axis.call(item["values"][i])))
			if kind=="area" and n>1:
				for i: int in range(n-1):
					var a: Vector2=points[i]; var b: Vector2=points[i+1]
					# Split at zero to keep polygons non-self-intersecting.
					if (a.y-zero)*(b.y-zero)<0:
						var cross: Vector2=a.lerp(b,(zero-a.y)/(b.y-a.y))
						canvas.draw_colored_polygon(PackedVector2Array([a,cross,Vector2(a.x,zero)]),Color(c,0.18))
						canvas.draw_colored_polygon(PackedVector2Array([cross,b,Vector2(b.x,zero)]),Color(c,0.18))
					elif not is_equal_approx(a.y,zero) or not is_equal_approx(b.y,zero):
						var poly: PackedVector2Array=[a,b,Vector2(b.x,zero),Vector2(a.x,zero)]
						if not Geometry2D.triangulate_polygon(poly).is_empty(): canvas.draw_colored_polygon(poly,Color(c,0.18))
			if n>1: canvas.draw_polyline(points,c,maxf(1,2*u),true)
			for i: int in range(n):
				if n<=40: canvas.draw_circle(points[i],2.7*u,c,true,-1,true)
				if s["values"] and i%stride==0: label(canvas,points[i]+Vector2(-30,-7)*u,NotLightChartModel.number(item["values"][i]),fs,fg,60*u)
		return
	for i: int in range(n):
		var pos: float = 0.0; var neg: float = 0.0
		for j: int in range(series.size()):
			var item: Dictionary = series[j]; var v: float = item["values"][i]
			var start: float = 0.0; var end: float = v
			var w: float = cell*0.8/series.size(); var offset: float = cell*0.1+j*w
			if kind=="histogram": w=cell; offset=0
			if kind=="stack":
				w=cell*0.68; offset=cell*0.16; start=pos if v>=0 else neg; end=start+v
				if v>=0: pos=end
				else: neg=end
			var a: float=axis.call(start); var b: float=axis.call(end)
			var r: Rect2=Rect2(minf(a,b),p.position.y+i*cell+offset,absf(a-b),w*0.9) if horizontal else Rect2(p.position.x+i*cell+offset,minf(a,b),w*(1.0 if kind=="histogram" else 0.9),absf(a-b))
			if r.has_area(): canvas.draw_rect(r,color_of(item));
			if kind=="histogram" and r.has_area(): canvas.draw_rect(r,Color(border,0.7),false,maxf(0.5,u))
			if s["values"] and n*series.size()<=24 and kind!="stack":
				if horizontal:
					if r.size.x>40*u: label(canvas,Vector2(r.position.x,r.get_center().y+4*u),NotLightChartModel.number(v),fs,Color.WHITE,r.size.x)
				else: label(canvas,Vector2(r.get_center().x-25*u,r.position.y-4*u),NotLightChartModel.number(v),fs,fg,50*u)

static func _radial(canvas: CanvasItem,p: Rect2,s: Dictionary,u: float,fs: int,fg: Color,muted: Color,border: Color,surface: Color) -> void:
	var series: Array=s["series"]; var labels: Array=s["labels"]; var n: int=labels.size(); var center: Vector2=p.get_center(); var r: float=minf(p.size.x,p.size.y)*0.39
	if s["kind"]=="radar":
		var high: float=0.0
		for item: Dictionary in series: high=maxf(high,float(item["values"].max()))
		for level: int in range(1,5):
			var ring: PackedVector2Array=[]
			for i: int in range(n+1): ring.append(center+Vector2.from_angle(-PI/2+TAU*i/n)*r*level/4.0)
			if s["grid"]: canvas.draw_polyline(ring,border,maxf(0.5,u),true)
		for i: int in range(n):
			var dir: Vector2=Vector2.from_angle(-PI/2+TAU*i/n)
			if s["grid"]: canvas.draw_line(center,center+dir*r,border,maxf(0.5,u),true)
			if n<=24: label(canvas,center+dir*(r+15*u)+Vector2(-34,4)*u,labels[i],fs,muted,68*u)
		for item: Dictionary in series:
			var ring: PackedVector2Array=[]; var c: Color=color_of(item)
			for i: int in range(n): ring.append(center+Vector2.from_angle(-PI/2+TAU*i/n)*r*float(item["values"][i])/high)
			if not Geometry2D.triangulate_polygon(ring).is_empty(): canvas.draw_colored_polygon(ring,Color(c,0.15))
			ring.append(ring[0]); canvas.draw_polyline(ring,c,2*u,true)
		return
	var vals: Array=series[0]["values"]; var total: float=0.0
	for v: float in vals: total+=v
	var angle: float=-PI/2
	for i: int in range(n):
		var fraction: float=float(vals[i])/total
		if fraction<=0: continue
		var end: float=angle+TAU*fraction
		var points: PackedVector2Array=[center]
		var steps: int=maxi(2,ceili(fraction*100))
		for j: int in range(steps+1): points.append(center+Vector2.from_angle(lerpf(angle,end,float(j)/steps))*r)
		if fraction>=0.999999: canvas.draw_circle(center,r,NotLightChartModel.slice_color(s,i),true,-1,true)
		elif not Geometry2D.triangulate_polygon(points).is_empty(): canvas.draw_colored_polygon(points,NotLightChartModel.slice_color(s,i))
		if fraction>0.06 and s["values"]:
			var at: Vector2=center+Vector2.from_angle((angle+end)*0.5)*r*0.78
			label(canvas,at+Vector2(-23,4)*u,"%.0f%%"%(fraction*100),fs,Color.WHITE,46*u)
		angle=end
	if s["kind"]=="donut":
		canvas.draw_circle(center,r*0.49,surface,true,-1,true)
		label(canvas,center+Vector2(-r*0.48,5*u),NotLightChartModel.number(total),clampi(roundi(20*u),8,90),fg,r*0.96)

static func _heatmap(canvas: CanvasItem,p: Rect2,s: Dictionary,u: float,fs: int,muted: Color) -> void:
	var series: Array=s["series"]; var labels: Array=s["labels"]
	var low: float=INF; var high: float=-INF
	for item: Dictionary in series: low=minf(low,float(item["values"].min())); high=maxf(high,float(item["values"].max()))
	var cell: Vector2=p.size/Vector2(labels.size(),series.size())
	var stride: int=maxi(1,ceili(48*u/cell.x))
	for j: int in range(series.size()):
		label(canvas,Vector2(p.position.x-98*u,p.position.y+(j+0.5)*cell.y+4*u),series[j]["name"],fs,muted,92*u,HORIZONTAL_ALIGNMENT_RIGHT)
		for i: int in range(labels.size()):
			var v: float=series[j]["values"][i]; var f: float=(v-low)/(high-low) if high>low else 0.5
			var c: Color=Color("e5efe4").lerp(Color("237f52"),f)
			var at: Vector2=p.position+Vector2(i,j)*cell
			canvas.draw_rect(Rect2(at,cell-Vector2.ONE*minf(u,cell.x*0.15)),c)
			if s["values"] and cell.x>35*u: label(canvas,at+Vector2(0,cell.y*0.5+4*u),NotLightChartModel.number(v),fs,Color.WHITE if f>0.6 else Color("243c2d"),cell.x)
	for i: int in range(0,labels.size(),stride): label(canvas,Vector2(p.position.x+i*cell.x,p.end.y+18*u),labels[i],fs,muted,cell.x*stride)
	label(canvas,Vector2(p.position.x,p.position.y-5*u),"%s — %s"%[NotLightChartModel.number(low),NotLightChartModel.number(high)],fs,muted,p.size.x,HORIZONTAL_ALIGNMENT_RIGHT)
