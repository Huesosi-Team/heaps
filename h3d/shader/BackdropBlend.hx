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
		}
	};

}
