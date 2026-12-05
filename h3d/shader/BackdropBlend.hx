package h3d.shader;

class BackdropBlend extends hxsl.Shader {

	static var SRC = {
		@param var backdrop:Sampler2D;
		@const var mode:Int;
		var pixelColor:Vec4;
		var outputPosition:Vec4;
		function fragment() {
			var dst = backdrop.get(screenToUv(outputPosition.xy)).rgb;
			if(mode == 0) pixelColor.rgb = min(dst / max(1.0 - pixelColor.rgb, vec3(0.0001)), vec3(1.0));
			else if(mode == 1) {
				var src = pixelColor.rgb;
				var curve = mix(((16.0 * dst - 12.0) * dst + 4.0) * dst, sqrt(dst), step(vec3(0.25), dst));
				var dark = dst - (1.0 - 2.0 * src) * dst * (1.0 - dst);
				var light = dst + (2.0 * src - 1.0) * (curve - dst);
				pixelColor.rgb = mix(dark, light, step(vec3(0.5), src));
			}
			else if(mode == 2) {
				var src = pixelColor.rgb;
				pixelColor.rgb = mix(2.0 * src * dst, 1.0 - 2.0 * (1.0 - src) * (1.0 - dst), step(vec3(0.5), dst));
			}
			else if(mode == 3) {
				var src = pixelColor.rgb;
				pixelColor.rgb = mix(2.0 * src * dst, 1.0 - 2.0 * (1.0 - src) * (1.0 - dst), step(vec3(0.5), src));
			}
			else if(mode == 4) pixelColor.rgb = 1.0 - min((1.0 - dst) / max(pixelColor.rgb, vec3(0.0001)), vec3(1.0));
			else if(mode == 5) pixelColor.rgb = abs(dst - pixelColor.rgb);
			else if(mode == 6) pixelColor.rgb = 1.0 - abs(1.0 - dst - pixelColor.rgb);
			else if(mode == 7) pixelColor.rgb = max(dst, pixelColor.rgb);
			else if(mode == 8) pixelColor.rgb = min(dst, pixelColor.rgb);
		}
	};

}
