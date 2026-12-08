package hxd.snd;

#if (hl && hlopus)

class OpusData extends Data {

	var file : opus.OpusFile;
	var currentSample : Int;

	public function new( bytes : haxe.io.Bytes ) {
		file = new opus.OpusFile(bytes);
		channels = file.channels;
		samplingRate = file.sampleRate;
		samples = file.samples;
		sampleFormat = I16;
	}

	public static function isOpus( bytes : haxe.io.Bytes ) {
		if( bytes.length < 28 || bytes.getString(0, 4) != "OggS" ) return false;
		var pos = 27 + bytes.get(26);
		return pos + 8 <= bytes.length && bytes.getString(pos, 8) == "OpusHead";
	}

	override function decodeBuffer(out:haxe.io.Bytes, outPos:Int, sampleStart:Int, sampleCount:Int) {
		var bytesNeeded = sampleCount * getBytesPerSample();
		if( currentSample != sampleStart ) {
			if( !file.seek(sampleStart) ) {
				currentSample = -1;
				out.fill(outPos, bytesNeeded, 0);
				return;
			}
			currentSample = sampleStart;
		}
		var pos = outPos;
		while( bytesNeeded > 0 ) {
			var read = file.read(out, pos, bytesNeeded);
			if( read < 0 ) throw "Failed to decode opus data";
			if( read == 0 ) {
				out.fill(pos, bytesNeeded, 0);
				break;
			}
			bytesNeeded -= read;
			pos += read;
		}
		currentSample += sampleCount;
	}

}

#end
