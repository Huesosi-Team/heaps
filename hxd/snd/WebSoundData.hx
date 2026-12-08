package hxd.snd;

#if js

class WebSoundData extends Data {

	var buffer : haxe.io.Bytes;
	var onEnd : Void -> Void;
	var loading : Bool = false;

	public function new( bytes : haxe.io.Bytes, ?hintChannels : Int = 2, ?hintRate : Int = 44100 ) {
		channels = hintChannels;
		samplingRate = hintRate;
		sampleFormat = F32;

		var ctx = hxd.snd.webaudio.Context.get();
		if( ctx == null || bytes == null ) return;

		loading = true;
		samplingRate = Std.int(ctx.sampleRate);
		ctx.decodeAudioData(bytes.getData(), processBuffer, function(_) {
			loading = false;
			if( onEnd != null ) {
				var cb = onEnd;
				onEnd = null;
				cb();
			}
		});
	}

	override function isLoading() {
		return loading || buffer == null;
	}

	override public function load( onEnd : Void -> Void ) {
		if( !isLoading() ) onEnd() else this.onEnd = onEnd;
	}

	function processBuffer( buf : js.html.audio.AudioBuffer ) {
		loading = false;
		channels = buf.numberOfChannels > 0 ? buf.numberOfChannels : 1;
		samplingRate = Std.int(buf.sampleRate);
		samples = buf.length;

		if( channels == 1 ) {
			var mono = buf.getChannelData(0);
			buffer = haxe.io.Bytes.ofData(mono.buffer);
		} else {
			var left = buf.getChannelData(0);
			var right = buf.numberOfChannels < 2 ? left : buf.getChannelData(1);
			var join = new hxd.impl.TypedArray.Float32Array(buf.length * 2);
			var w = 0;
			for( i in 0...buf.length ) {
				join[w++] = left[i];
				join[w++] = right[i];
			}
			buffer = haxe.io.Bytes.ofData(join.buffer);
		}

		if( onEnd != null ) {
			var cb = onEnd;
			onEnd = null;
			cb();
		}
	}

	override function decodeBuffer( out : haxe.io.Bytes, outPos : Int, sampleStart : Int, sampleCount : Int ) {
		final stride = 4 * channels;
		if( buffer == null ) {
			out.fill(outPos, sampleCount * stride, 0);
			return;
		}
		final totalBytes = buffer.length;
		final startByte = sampleStart * stride;
		final wantedBytes = sampleCount * stride;
		if( startByte >= totalBytes ) {
			out.fill(outPos, wantedBytes, 0);
			return;
		}
		final copyBytes = Std.int(Math.min(wantedBytes, totalBytes - startByte));
		out.blit(outPos, buffer, startByte, copyBytes);
		if( copyBytes < wantedBytes )
			out.fill(outPos + copyBytes, wantedBytes - copyBytes, 0);
	}

}

#end