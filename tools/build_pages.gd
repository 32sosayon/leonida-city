extends SceneTree
## Pre-construye los Texture2DArray (paginas de 512 capas, 256x256, DXT5 con mipmaps) y los guarda en baked/page_<cls>_<n>.res
## Uso: godot --headless --path leonida_godot --script res://tools/build_pages.gd

const DATA_DIR := "C:/Users/Admin/Documents/saaaaa/godot_sa/data"

func _init() -> void:
	var baked := ProjectSettings.globalize_path("res://baked")
	var tl = JSON.parse_string(FileAccess.get_file_as_string(baked.path_join("textures.json")))
	var page_size := int(tl["page"])
	var blank := Image.create(256, 256, true, Image.FORMAT_RGBA8)
	blank.fill(Color(0.5, 0.5, 0.5, 0.99))
	blank.generate_mipmaps()
	blank.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC)
	for cls in ["solid", "foliage"]:
		var names: Array = tl[cls]
		var pages := int(ceil(float(names.size()) / float(page_size)))
		for page in pages:
			var out_path := baked.path_join("page_%d_%d.res" % [0 if cls == "solid" else 1, page])
			var images: Array[Image] = []
			for i in page_size:
				var idx := page * page_size + i
				var img: Image = null
				if idx < names.size():
					var p := DATA_DIR.path_join("textures").path_join(str(names[idx]) + ".png")
					if FileAccess.file_exists(p):
						img = Image.load_from_file(p)
				if img == null or img.is_empty():
					images.append(blank.duplicate())
					continue
				img.convert(Image.FORMAT_RGBA8)
				if img.get_width() != 256 or img.get_height() != 256:
					img.resize(256, 256, Image.INTERPOLATE_BILINEAR)
				var c0 := img.get_pixel(0, 0)
				img.set_pixel(0, 0, Color(c0.r, c0.g, c0.b, minf(c0.a, 0.99)))
				img.generate_mipmaps()
				img.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC)
				images.append(img)
			var f := FileAccess.open(out_path.replace(".res", ".bin"), FileAccess.WRITE)
			var lsize := (images[0] as Image).get_data().size()
			f.store_32(lsize)
			for im in images:
				f.store_buffer((im as Image).get_data())
			f.close()
			print("PAGE ", cls, " ", page, " layer_bytes=", lsize, " fmt=", (images[0] as Image).get_format())
		print("PAGES LISTO")
	quit()
