package hxd.res;

enum abstract ImageFormat(Int) {
	var Jpg = 0;
	var Png = 1;
	var Gif = 2;
	var Tga = 3;
	var Dds = 4;
	var Raw = 5;
	var Hdr = 6;
	var Sdl = 7;

	/*
		Tells if we might not be able to directly decode the image without going through a loadBitmap async call.
		This for example occurs when we want to decode progressive JPG in JS.
	 */
	public var useLoadBitmap(get, never):Bool;

	inline function get_useLoadBitmap() {
		#if hl
		return false;
		#else
		return this == Jpg.toInt();
		#end
	}

	inline function toInt()
		return this;

	public function getName() {
		return switch ((cast this : ImageFormat)) {
			case Jpg: "JPG";
			case Png: "PNG";
			case Gif: "GIF";
			case Tga: "TGA";
			case Dds: "DDS";
			case Raw: "RAW";
			case Hdr: "HDR";
			case Sdl: "SDL";
		};
	}
}

enum ImageInfoFlag {
	IsCube;
	Dxt10Header;
}

@:allow(hxd.res.Image)
class ImageInfo {
	public var width(default, null):Int = 0;
	public var height(default, null):Int = 0;
	public var mipLevels(default, null):Int = 1;
	public var mipOffset(default, null):Int = 0;
	public var layerCount(default, null):Int = 1;
	public var flags(default, null):haxe.EnumFlags<ImageInfoFlag>;
	public var dataFormat(default, null):ImageFormat;
	public var pixelFormat(default, null):PixelFormat;

	public function new() {
		flags = new haxe.EnumFlags();
	}
}

@:access(h3d.mat.Texture)
@:access(hxd.res.TextureStream)
class Image extends Resource {
	var watchRegistered = false;

	var tex:h3d.mat.Texture;
	var inf:ImageInfo;
	var texFormat:h3d.mat.Data.TextureFormat;
	var loadedData:haxe.io.Bytes;

	public var enableAsyncLoading:Bool;

	/**
		Handles the asynchronous loading and mip levels streaming of the texture (see TextureStream)
	**/
	public var stream(default, null) : TextureStream;

	/**
		Disable the mip levels streaming : the texture is loaded at full resolution.
		If set after the texture is loaded, it is reloaded at full resolution on the next streaming update.
	**/
	public var disableStreaming = false;

	public inline function getFormat() {
		return getInfo().dataFormat;
	}

	public inline function getPixelFormat() {
		return getInfo().pixelFormat;
	}

	public inline function getSize() {
		return getInfo();
	}

	public function getInfo() {
		if (inf != null)
			return inf;
		var inf = new ImageInfo();
		var f = entry.open();
		f.fetch(256); // should be enough to fit DDS header
		var head = try f.readUInt16() catch (e:haxe.io.Eof) 0;
		switch (head) {
			case 0x4444: // DDS
				inf.dataFormat = Dds;
				f.skip(10);
				inf.height = f.readInt32();
				inf.width = f.readInt32();
				f.skip(2 * 4);
				inf.mipLevels = f.readInt32();
				f.skip(12 * 4);
				var caps = f.readInt32();
				var fourCC = f.readInt32();
				var bpp = f.readInt32();
				var rMask = f.readInt32();
				var gMask = f.readInt32();
				var bMask = f.readInt32();
				var aMask = f.readInt32();
				var caps2 = f.readInt32();
				var cubes = f.readInt32();
				if (cubes & 0xFE00 == 0xFE00) // all 6 surfaces required
					inf.flags.set(IsCube);
				switch (fourCC & 0xFFFFFF) {
					case 0x545844: /* DXT */
						var dxt = (fourCC >>> 24) - "0".code;
						inf.pixelFormat = switch (dxt) {
							case 1: S3TC(1);
							case 2, 3: S3TC(2);
							case 4, 5: S3TC(3);
							default: null;
						}
					case 0x495441: /* ATI */
						var v = (fourCC >>> 24) - "0".code;
						inf.pixelFormat = switch (v) {
							case 1: S3TC(4);
							case 2: S3TC(5);
							default: null;
						}
					case 0x344342: inf.pixelFormat = S3TC(4); /* BC4 */
					case 0x354342: inf.pixelFormat = S3TC(5); /* BC5 */
					case _ if (fourCC == 0x30315844 /* DX10 */):
						f.skip(3 * 4);
						inf.flags.set(Dxt10Header);
						var dxgi = f.readInt32(); // DXGI_FORMAT_xxxx value
						inf.pixelFormat = switch (dxgi) {
							case 28:
								RGBA;
							case 71: // BC1_UNORM
								S3TC(1);
							case 74: // BC2_UNORM
								S3TC(2);
							case 77: // BC3_UNORM
								S3TC(3);
							case 95: // BC6H_UF16
								S3TC(6);
							case 98: // BC7_UNORM
								S3TC(7);
							default:
								throw entry.path + " has unsupported DXGI format " + dxgi;
						}
						var imgType = f.readInt32();
						f.skip(4);
						inf.layerCount = f.readInt32();
					case 111: // D3DFMT_R16F
						inf.pixelFormat = R16F;
					case 112: // D3DFMT_G16R16F
						inf.pixelFormat = RG16F;
					case 113: // D3DFMT_A16B16G16R16F
						inf.pixelFormat = RGBA16F;
					case 114: // D3DFMT_R13F
						inf.pixelFormat = R32F;
					case 115: // D3DFMT_G32R32F
						inf.pixelFormat = RG32F;
					case 116: // D3DFMT_A32B32G32R32F
						inf.pixelFormat = RGBA32F;
					case 0:
						// RGB
						switch ([bpp, rMask, gMask, bMask, aMask]) {
							case [32, 0xFF0000, 0xFF00, 0xFF, 0xFF000000]:
								inf.pixelFormat = BGRA;
							case [32, 0xFF, 0xFF00, 0xFF0000, 0xFF000000]:
								inf.pixelFormat = RGBA;
							case [16, 0xFFFF, 0, 0, 0]:
								inf.pixelFormat = R16U;
							case [8, 0xFF, 0, 0, 0]:
								inf.pixelFormat = R8;
							case [16, 0xFF, 0xFF00, 0, 0]:
								inf.pixelFormat = RG8;
							case [16, 0xFF, 0, 0, 0xFF00]:
								inf.pixelFormat = RG8;
							case [32, 0xFFFF, 0xFFFF0000, 0, 0]:
								inf.pixelFormat = RG16U;
							default:
								throw "Unsupported RGB DDS " + bpp + "bits " + StringTools.hex(rMask) + "/" + StringTools.hex(gMask) + "/"
									+ StringTools.hex(bMask) + "/" + StringTools.hex(aMask);
						}
					case 36:
						inf.pixelFormat = RGBA16U;
					default:
				}

				if (inf.pixelFormat == null) {
					var fid = String.fromCharCode(fourCC & 0xFF) + String.fromCharCode((fourCC >> 8) & 0xFF) + String.fromCharCode((fourCC >> 16) & 0xFF)
						+ String.fromCharCode(fourCC >>> 24);
					if (fourCC & 0xFF == fourCC)
						fid = "" + fourCC;
					throw entry.path + " has unsupported 4CC " + fid;
				}

			case 0x3F23: // HDR RADIANCE
				inf.dataFormat = Hdr;
				while (f.readLine() != "") {}
				var parts = f.readLine().split(" ");
				inf.pixelFormat = RGBA32F;
				inf.height = Std.parseInt(parts[1]);
				inf.width = Std.parseInt(parts[3]);

			case _ if (entry.extension == "raw"):
				inf.dataFormat = Raw;
				inf.pixelFormat = R32F;
				var size = Std.int(Math.sqrt(entry.size >> 2));
				if (entry.size != size * size * 4) {
					var size2 = Std.int(Math.sqrt(entry.size >> 1));
					if (entry.size == size2 * size2 * 2) {
						inf.pixelFormat = R16F;
						size = size2;
					} else
						throw "RAW format does not match 32 bit per components on " + size + "x" + size;
				}
				inf.width = inf.height = size;

			default:
				var w = 0;
				var h = 0;
				try {
					if (head == 0x5089) {
						f.bigEndian = true;
						f.skip(10);
						if (f.readInt32() == 0x49484452) {
							w = f.readInt32();
							h = f.readInt32();
						}
					}
				} catch (e:haxe.io.Eof) {
					w = h = 0;
				}
				f.close();
				f = null;
				#if hl
				if (w <= 0 || h <= 0) {
					var bytes = getData();
					if (!format.hl.Native.imgInfo(bytes.getData(), bytes.length, w, h))
						throw "Unsupported texture format " + entry.path;
				}
				inf.dataFormat = switch (head) {
					case 0xD8FF: Jpg;
					case 0x5089: Png;
					case 0x4947: Gif;
					default: entry.extension == "tga" ? Tga : Sdl;
				};
				inf.pixelFormat = BGRA;
				inf.width = w;
				inf.height = h;
				#else
				throw "Unsupported texture format " + entry.path;
				#end
		}

		if (f != null)
			f.close();
		if (inf.pixelFormat == null)
			throw "Unsupported internal format (" + entry.path + ")";

		var maxSize = inf.mipLevels > 1 ? getMipMapMaxSize(this) : 0;
		if (maxSize != 0) {
			// Check next miplevel dimensions are divisible by 4.
			while ((inf.width | inf.height) & 7 == 0 && inf.width >> 1 >= maxSize && inf.height >> 1 >= maxSize) {
				inf.width >>= 1;
				inf.height >>= 1;
				inf.mipLevels--;
				inf.mipOffset++;
			}
		}

		this.inf = inf;
		return inf;
	}

	public function getPixels(?fmt:PixelFormat, ?index:Int) {
		var pixels:hxd.Pixels;
		if (index == null)
			index = 0;
		switch (getInfo().dataFormat) {
			case Png, Jpg, Gif, Tga, Sdl:
				var bytes = getData(); // using getTmpBytes cause bug in E2
				#if hl
				if (fmt == null)
					fmt = inf.pixelFormat;
				pixels = decodeSDL(bytes, inf.width, inf.height, fmt);
				if (pixels == null)
					throw "Failed to decode image " + entry.path;
				#else
				throw "Unsupported texture format " + entry.path;
				#end
			case Dds:
				var pos = 128;
				var mipLevel = 0;
				if (inf.flags.has(Dxt10Header))
					pos += 20;
				index += inf.mipOffset;
				if (index > 0) {
					var totLevels = inf.mipLevels + inf.mipOffset;
					var bpp = hxd.Pixels.calcStride(1, inf.pixelFormat);
					var layer = Std.int(index / totLevels);
					mipLevel = index % totLevels;
					var totSize = 0;
					for (i in 0...totLevels) {
						var w = (inf.width << inf.mipOffset) >> i;
						var h = (inf.height << inf.mipOffset) >> i;
						if (w == 0)
							w = 1;
						if (h == 0)
							h = 1;
						var size = hxd.Pixels.calcDataSize(w, h, inf.pixelFormat);
						totSize += size;
						if (i < mipLevel)
							pos += size
						else if (layer == 0)
							break;
					}
					pos += totSize * layer;
				}
				var bytes;
				var w = inf.width >> (mipLevel - inf.mipOffset);
				var h = inf.height >> (mipLevel - inf.mipOffset);
				if (w == 0)
					w = 1;
				if (h == 0)
					h = 1;
				if (inf.mipLevels + inf.mipOffset == 1 && !inf.flags.has(IsCube)) {
					bytes = getData();
				} else {
					var size = hxd.Pixels.calcDataSize(w, h, inf.pixelFormat);
					bytes = haxe.io.Bytes.alloc(size);
					entry.readFull(bytes, pos, size);
					pos = 0;
				}
				pixels = new hxd.Pixels(w, h, bytes, inf.pixelFormat, pos);
			case Raw:
				var bytes = getData();
				pixels = new hxd.Pixels(inf.width, inf.height, bytes, inf.pixelFormat);
			case Hdr:
				var data = hxd.fmt.hdr.Reader.decode(getData(), false);
				pixels = new hxd.Pixels(data.width, data.height, data.bytes, inf.pixelFormat);
		}
		if (fmt != null)
			pixels.convert(fmt);
		return pixels;
	}

	#if hl
	static function decodeSDL(src:haxe.io.Bytes, width:Int, height:Int, requestedFmt:hxd.PixelFormat) {
		var outFmt = requestedFmt;
		var ifmt:format.hl.Native.PixelFormat = switch (requestedFmt) {
			case RGBA: RGBA;
			case BGRA: BGRA;
			case ARGB: ARGB;
			default:
				outFmt = BGRA;
				BGRA;
		};
		var dst = haxe.io.Bytes.alloc(width * height * 4);
		if (!format.hl.Native.imgDecode(src.getData(), src.length, dst.getData(), width, height, width * 4, ifmt, 0))
			return null;
		var pix = new hxd.Pixels(width, height, dst, outFmt);
		return pix;
	}
	#end

	public function toBitmap():hxd.BitmapData {
		getInfo();
		var bmp = new hxd.BitmapData(inf.width, inf.height);
		var pixels = getPixels();
		bmp.setPixels(pixels);
		pixels.dispose();
		return bmp;
	}

	function watchCallb() {
		var prevInfo = inf;
		inf = null;
		try {
			getInfo();
		} catch ( e : Dynamic ) {
			inf = prevInfo;
			return;
		}
		if (stream != null)
			stream.cancel();
		updateStream();
		var s = getSize();
		if (prevInfo.width != s.width || prevInfo.height != s.height)
			tex.resize(s.width, s.height);
		tex.realloc = null;
		loadTexture();
	}

	function updateStream() {
		if (getFormat().useLoadBitmap) {
			if (stream != null)
				stream.cancel();
			stream = null;
			tex.flags.unset(Streamed);
		} else if (stream == null)
			stream = new TextureStream(this);
		else
			stream.update();
	}

	/**
		Load synchronously the texture (up to the given size for a streamed texture, 0 for full resolution) and returns it.
		Use this when the texture data is required immediately (bakes, caches, etc.)
	**/
	public function loadSync(maxSize = 0) {
		toTexture();
		if (stream != null)
			stream.loadSync(maxSize);
		else if (tex.t == null)
			loadTexture(true);
		return tex;
	}

	function loadFull(?data:haxe.io.Bytes) {
		if (tex.residentMip != 0) {
			tex.dispose();
			tex.residentMip = 0;
		}
		tex.alloc();
		switch (inf.dataFormat) {
			case Dds:
				var pos = inf.flags.has(Dxt10Header) ? 148 : 128;
				for (layer in 0...tex.layerCount) {
					for (mip in 0...inf.mipOffset) {
						var w = (inf.width << inf.mipOffset) >> mip;
						var h = (inf.height << inf.mipOffset) >> mip;
						var size = hxd.Pixels.calcDataSize(w, h, inf.pixelFormat);
						pos += size;
					}
					for (mip in 0...inf.mipLevels) {
						var w = inf.width >> mip;
						var h = inf.height >> mip;
						if (w == 0)
							w = 1;
						if (h == 0)
							h = 1;
						var size = hxd.Pixels.calcDataSize(w, h, inf.pixelFormat);
						var bytes = data == null ? entry.fetchBytes(pos, size) : data;
						tex.uploadPixels(new hxd.Pixels(w, h, bytes, inf.pixelFormat, data == null ? 0 : pos), mip, layer);
						pos += size;
					}
				}
			default:
				loadedData = data;
				for (layer in 0...tex.layerCount) {
					for (mip in 0...inf.mipLevels) {
						var pixels = getPixels(tex.format, layer * inf.mipLevels + mip);
						tex.uploadPixels(pixels, mip, layer);
						pixels.dispose();
					}
				}
				loadedData = null;
		}
	}

	function getData() {
		return loadedData != null ? loadedData : entry.getBytes();
	}

	function loadTexture(sync = false) {
		if (getFormat().useLoadBitmap) {
			// use native decoding
			tex.flags.set(Loading);
			entry.loadBitmap(function(bmp) {
				var bmp = bmp.toBitmap();
				tex.alloc();
				tex.uploadBitmap(bmp);
				bmp.dispose();
				tex.realloc = () -> loadTexture();
				tex.flags.unset(Loading);
				if (tex.waitLoads != null) {
					var arr = tex.waitLoads;
					tex.waitLoads = null;
					for (f in arr)
						f();
				}

				if (ENABLE_AUTO_WATCH && !watchRegistered) {
					watchRegistered = true;
					watch(watchCallb);
				}
			});
			return;
		}

		function load() {
			tex.customMipLevels = inf.mipLevels;
			if (stream != null)
				stream.load(sync);
			else
				loadFull();
			tex.realloc = () -> loadTexture();
			if (ENABLE_AUTO_WATCH && !watchRegistered) {
				watchRegistered = true;
				watch(watchCallb);
			}
		}
		if (entry.isAvailable)
			load();
		else
			entry.load(load);
	}

	public function toTexture():h3d.mat.Texture {
		if (tex != null)
			return tex;
		getInfo();
		var flags:Array<h3d.mat.Data.TextureFlags> = [NoAlloc];
		var fmt = inf.pixelFormat;
		// for these formats, we will ignore the pixel format and always use native one
		// our decoders most likely allows to decode in correct format anyway
		if (fmt == BGRA || fmt == ARGB || fmt == RGBA)
			fmt = h3d.mat.Texture.nativeFormat;
		if (inf.flags.has(IsCube))
			flags.push(Cube);
		if (inf.mipLevels > 1) {
			flags.push(MipMapped);
			flags.push(ManualMipMapGen);
		}
		if (inf.layerCount > 1)
			tex = new h3d.mat.TextureArray(inf.width, inf.height, inf.layerCount, flags, fmt);
		else
			tex = new h3d.mat.Texture(inf.width, inf.height, flags, fmt);
		texFormat = fmt;
		if (DEFAULT_FILTER != Linear)
			tex.filter = DEFAULT_FILTER;
		tex.setName(entry.path);
		setupTextureFlags(tex);
		updateStream();
		// DirectX12 texture array triggers an access violation.
		if (tex.flags.has(IsArray) || !tex.flags.has(LazyLoading))
			loadTexture();
		else
			tex.realloc = () -> loadTexture();
		return tex;
	}

	/**
		Returns a tile of the whole texture : the texture is loaded at full resolution and is not streamed.
	**/
	public function toTile():h2d.Tile {
		getInfo();
		disableStreaming = true;
		toTexture();
		updateStream();
		if (tex.residentMip > 0 || tex.isPlaceholder)
			loadTexture(true);
		return h2d.Tile.fromTexture(tex).sub(0, 0, inf.width, inf.height);
	}

	/**
		Specify if we will automatically convert non-power-of-two textures to power-of-two.
	**/
	public static var DEFAULT_FILTER:h3d.mat.Data.Filter = Linear;

	/**
		Reduce textures quality with mipmaps by only loading up to the desired size.
	**/
	public static var MIPMAP_MAX_SIZE = 0;

	static var ENABLE_AUTO_WATCH = true;

	/**
		Set to false to load synchronously the textures having the AsyncLoading flag.
	**/
	public static var ASYNC_LOADING = true;

	public static dynamic function setupTextureFlags(tex:h3d.mat.Texture) {}
	public static dynamic function getMipMapMaxSize(img:Image) return MIPMAP_MAX_SIZE;
}