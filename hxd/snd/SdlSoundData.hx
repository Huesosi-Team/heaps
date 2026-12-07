package hxd.snd;

#if hl

private typedef SoundFile = hl.Abstract<"fmt_snd">;

class SdlSoundData extends Data {

	var bytes : haxe.io.Bytes;
	var reader : SoundFile;
	var currentSample : Int;

	public function new( bytes : haxe.io.Bytes, ?ext : String ) {
		this.bytes = bytes;
		reader = snd_open(bytes, bytes.length, ext == null ? null : @:privateAccess ext.toUtf8());
		if( reader == null ) throw "Failed to decode sound data" + (ext == null ? "" : " (" + ext + ")");
		var c = 0, r = 0, s = 0;
		snd_info(reader, c, r, s);
		channels = c;
		samplingRate = r;
		samples = s;
		sampleFormat = I16;
	}

	override function decodeBuffer(out:haxe.io.Bytes, outPos:Int, sampleStart:Int, sampleCount:Int) {
		var bytesNeeded = sampleCount * getBytesPerSample();
		if( currentSample != sampleStart ) {
			if( !snd_seek(reader, sampleStart) ) {
				currentSample = -1;
				out.fill(outPos, bytesNeeded, 0);
				return;
			}
			currentSample = sampleStart;
		}
		var output : hl.Bytes = out;
		output = output.offset(outPos);
		while( bytesNeeded > 0 ) {
			var read = snd_read(reader, output, bytesNeeded);
			if( read < 0 ) throw "Failed to decode sound data";
			if( read == 0 ) {
				output.fill(0, bytesNeeded, 0);
				break;
			}
			bytesNeeded -= read;
			output = output.offset(read);
		}
		currentSample += sampleCount;
	}

	@:hlNative("fmt", "snd_open") static function snd_open( bytes : hl.Bytes, size : Int, ext : hl.Bytes ) : SoundFile {
		return null;
	}

	@:hlNative("fmt", "snd_info") static function snd_info( o : SoundFile, channels : hl.Ref<Int>, rate : hl.Ref<Int>, samples : hl.Ref<Int> ) : Void {
	}

	@:hlNative("fmt", "snd_seek") static function snd_seek( o : SoundFile, sample : Int ) : Bool {
		return false;
	}

	@:hlNative("fmt", "snd_read") static function snd_read( o : SoundFile, output : hl.Bytes, size : Int ) : Int {
		return 0;
	}

}

#end
