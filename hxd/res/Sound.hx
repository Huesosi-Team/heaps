package hxd.res;

enum SoundFormat {
	Wav;
	Mp3;
	OggVorbis;
	Opus;
	Flac;
	Aiff;
	Voc;
	Au;
	Shn;
	Raw;
	Midi;
	Speex;
	Mpeg;
	WebAudio;
	Module;
}

class Sound extends Resource {

	static var ENABLE_AUTO_WATCH = true;

	var data : hxd.snd.Data;
	var channel : hxd.snd.Channel;
	public var lastPlay(default, null) = 0.;

	public static function supportedFormat( fmt : SoundFormat ) {
		return switch( fmt ) {
		case Wav, Mp3, OggVorbis, Opus, Flac, WebAudio:
			#if (hl || js)
			return true;
			#else
			return false;
			#end
		case Aiff, Voc, Au, Shn, Raw, Midi, Speex, Mpeg, Module:
			#if hl
			return true;
			#else
			return false;
			#end
		}
	}

	public function getData() : hxd.snd.Data {
		if( data != null )
			return data;
		var bytes = entry.getBytes();
		var ext = entry.extension != null ? entry.extension.toLowerCase() : "";

		#if js
		data = new hxd.snd.WebSoundData(bytes);
		#elseif hl
		if( ext == "ogg" || ext == "opus" || (bytes != null && bytes.length >= 4 && bytes.getString(0, 4) == "OggS") ) {
			#if hlopus
			if( hxd.snd.OpusData.isOpus(bytes) )
				data = new hxd.snd.OpusData(bytes);
			else
				data = new hxd.snd.SdlSoundData(bytes, entry.extension);
			#else
			data = new hxd.snd.SdlSoundData(bytes, entry.extension);
			#end
		} else {
			data = new hxd.snd.SdlSoundData(bytes, entry.extension);
		}
		#else
		throw "Unsupported sound format on this target: " + entry.path;
		#end

		if( data == null )
			throw "Unsupported sound format " + entry.path;
		if ( ENABLE_AUTO_WATCH )
			watch(watchCallb);
		return data;
	}

	public function dispose() {
		stop();
		data = null;
	}

	public function stop() {
		if( channel != null ) {
			channel.stop();
			channel = null;
		}
	}

	public function play( ?loop = false, ?volume = 1., ?channelGroup, ?soundGroup ) {
		lastPlay = haxe.Timer.stamp();
		channel = hxd.snd.Manager.get().play(this, channelGroup, soundGroup);
		channel.loop = loop;
		channel.volume = volume;
		return channel;
	}

	public static function startWorker() {
		return false;
	}

	@:access(hxd.snd.ChannelBase)
	function watchCallb() {
		var old = this.data;
		this.data = null;
		var data = getData();
		if (old != null) {
			if (old.channels != data.channels || old.samples != data.samples || old.sampleFormat != data.sampleFormat || old.samplingRate != data.samplingRate) {
				var manager = hxd.snd.Manager.get();
				for ( ch in manager.getAll(this) ) {
					ch.duration = data.duration;
					ch.position = ch.position;
				}
			}
		}
	}

}