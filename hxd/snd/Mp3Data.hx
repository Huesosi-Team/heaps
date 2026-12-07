package hxd.snd;

#if hl

class Mp3Data extends SdlSoundData {

	public function new( bytes : haxe.io.Bytes ) {
		super(bytes, "mp3");
	}

}

#else

class Mp3Data extends Data {

	#if js
	var buffer : haxe.io.Bytes;
	var onEnd : Void -> Void;
	#end

	public function new( bytes : haxe.io.Bytes ) {
		var mp = new format.mp3.Reader(new haxe.io.BytesInput(bytes)).read();
		samples = mp.sampleCount;
		// Sadly mp3 is not meant to perfectly loop, let's try to extract the real number of samples that were actually encoded with LAME
		// http://gabriel.mp3-tech.org/mp3infotag.html
		var frame = mp.frames[0].data;
		var lame = -1;
		for( i in 0...frame.length - 24 )
			if( frame.get(i) == "L".code && frame.get(i + 1) == "A".code && frame.get(i + 2) == "M".code && frame.get(i + 3) == "E".code ) {
				lame = i;
				break;
			}
		if( lame >= 0 ) {
			var startEnd = (frame.get(lame + 21) << 16) | (frame.get(lame + 22) << 8) | frame.get(lame + 23);
			var start = startEnd >> 12;
			var end = startEnd & ((1 << 12) - 1);
			samples -= start + end + 1152; // first frame is empty
		}

		var header = mp.frames[0].header;
		sampleFormat = F32;
		samplingRate = format.mp3.Constants.MPEG.srEnum2Num(header.samplingRate);
		channels = header.channelMode == Mono ? 1 : 2;

		#if js

		var ctx = hxd.snd.webaudio.Context.get();
		if( ctx == null ) return;
		ctx.decodeAudioData(bytes.getData(), processBuffer);

		var decodedRate = Std.int(ctx.sampleRate);
		samples = Math.ceil(samples * decodedRate / samplingRate);
		samplingRate = decodedRate;

		#end
	}


	#if js

	override function isLoading() {
		return buffer == null;
	}

	override public function load(onEnd:Void->Void) {
		if( buffer != null ) onEnd() else this.onEnd = onEnd;
	}

	function processBuffer( buf : js.html.audio.AudioBuffer ) {
		var left = buf.getChannelData(0);
		samples = buf.length; // actual decoded samples

		if( channels == 1 ) {
			buffer = haxe.io.Bytes.ofData(left.buffer);
			return;
		}

		var right = buf.numberOfChannels < 2 ? left : buf.getChannelData(1);
		var join = new hxd.impl.TypedArray.Float32Array(left.length * 2);
		var w = 0;
		for( i in 0...buf.length ) {
			join[w++] = left[i];
			join[w++] = right[i];
		}

 		buffer = haxe.io.Bytes.ofData(join.buffer);
		if( onEnd != null ) {
			onEnd();
			onEnd = null;
		}
	}
	#end

	override function decodeBuffer(out:haxe.io.Bytes, outPos:Int, sampleStart:Int, sampleCount:Int) {
		#if js
		if( buffer == null ) {
			// not yet available : fill with blanks
			out.fill(outPos, sampleCount * 4 * channels, 0);
		} else {
			out.blit(outPos, buffer, sampleStart * 4 * channels, sampleCount * 4 * channels);
		}
		#else
		throw "MP3 decoding is not available for this platform";
		#end
	}

}

#end
