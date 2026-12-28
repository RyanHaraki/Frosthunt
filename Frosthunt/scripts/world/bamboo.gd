extends RefCounted

# A single opaque, two-sided surface per stand. The upper half of the UV
# atlas is fibrous culm, the lower half is a lance-shaped leaf with a pale midrib.
static func skin():
	var image=Image.create(128,256,false,Image.FORMAT_RGB8)
	var rng=RandomNumberGenerator.new()
	rng.seed=971
	for x in 128:
		var grain=rng.randf_range(.87,1.1)+sin(x*.33)*.07
		var edge=absf((x-63.5)/64.)
		for y in 128:
			var fibre=grain+rng.randf_range(-.055,.055)
			var stem=Color("b9c16d").lerp(Color("626f34"),y/145.)*fibre
			if y<6:stem=Color("3c481f")*fibre
			elif y<10:stem=Color("d1ba72")*fibre
			elif y<16:stem*=.76
			image.set_pixel(x,y,stem)
			var leaf=Color("93b03e").lerp(Color("395823"),edge*.55+y*.003)
			if edge<.04:leaf=Color("c6c574")
			image.set_pixel(x,y+128,leaf*(fibre+.07*sin(edge*32.+y*.55)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func strip(st,a,b,c,d,u,v,s,t,shade):
	st.set_color(shade)
	var normal=(c-a).cross(b-a).normalized()
	st.set_normal(normal)
	for i in [0,1,2,2,1,3]:
		st.set_uv(Vector2(u if i%2==0 else s,v if i<2 else t))
		st.add_vertex([a,b,c,d][i])

static func mesh(grove):
	var mat=grove.petals()
	mat.albedo_texture=skin()
	var st=grove.surface(mat)
	var rng=RandomNumberGenerator.new()
	rng.seed=159
	for i in 7:
		var radial=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var foot=radial*sqrt(i)*.32-Vector3.UP*.29
		var height=3.42 if i==0 else rng.randf_range(2.05,3.25)
		var lean=radial*rng.randf_range(.08,.46)
		var shade=Color.WHITE.lerp(Color("a4ac65"),rng.randf())
		var start=foot
		var radius=rng.randf_range(.043,.072)
		for j in 7:
			var f=(j+1.)/7.
			var end=foot+Vector3.UP*height*f+lean*f*f
			var tip=radius*(1.-.09*f)
			for k in 5:
				var a=Vector3.RIGHT.rotated(Vector3.UP,k*TAU/5.)
				var b=a.rotated(Vector3.UP,TAU/5.)
				strip(st,start+b*radius,start+a*radius,end+b*tip,end+a*tip,k*.2,.489,(k+1)*.2,.01,shade)
			start=end
			radius=tip
			if j<2 or j==3:continue
			var out=radial.rotated(Vector3.UP,j*2.4)
			var twig=out*.43+Vector3.UP*rng.randf_range(.14,.33)
			strip(st,end,end+Vector3.UP*.027,end+twig,end+twig+Vector3.UP*.008,.2,.36,.35,.17,shade)
			for n in 5:
				var root=end+twig*(.32+.17*n)
				var axis=out.rotated(Vector3.UP,(n-2)*.56)
				var side=axis.cross(Vector3.UP)*rng.randf_range(.044,.072)
				var mid=root+axis*.24+Vector3.UP*rng.randf_range(-.03,.13)
				var point=mid+axis*rng.randf_range(.24,.49)-Vector3.UP*rng.randf_range(.08,.28)
				strip(st,root-side*.07,root+side*.07,mid-side,mid+side,0.,.99,1.,.79,shade)
				strip(st,mid-side,mid+side,point-side*.025,point+side*.025,0.,.79,1.,.52,shade)
	st.index()
	return st.commit()
