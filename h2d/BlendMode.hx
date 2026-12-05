package h2d;

/**
	The blending rules when rendering a Tile/Material.
**/
enum BlendMode {
	/**
		`Out = 1 * Src + 0 * Dst`
	**/
	None;
	/**
		`Out = SrcA * Src + (1 - SrcA) * Dst`
	**/
	Alpha;
	/**
		`Out = SrcA * Src + 1 * Dst`
	**/
	Add;
	/**
		`Out = Src + (1 - SrcA) * Dst`
	**/
	AlphaAdd;
	/**
		`Out = (1 - Dst) * Src + 1 * Dst`
	**/
	SoftAdd;
	/**
		`Out = Dst * Src * SrcA + (1 - SrcA) * Dst`
	**/
	Multiply;
	/**
		`Out = Dst * Src + (1 - SrcA) * Dst`
	**/
	AlphaMultiply;
	/**
		`Out = 0 * Src + (1 - Srb) * Dst`
	**/
	Erase;
	/**
		`Out = SrcA * Src + (1 - SrcA * Src) * Dst`
	**/
	Screen;
	/**
		`Out = 1 * Dst - SrcA * Src`
	**/
	Sub;
	/**
		The output color is the max of the source and dest colors.  
		The blend parameters Src and Dst are ignored for this equation.  
		`Out = MAX( Src, Dst )`
	**/
	Max;
	/**
		The output color is the min of the source and dest colors.  
		The blend parameters Src and Dst are ignored for this equation.  
		`Out = MAX( Src, Dst )`
	**/
	Min;
	/**
		`Out = 0 * Src + (1 - SrcA) * Dst`
	**/
	EraseAlpha;
	/**
		`Out = (1 - Dst) * SrcA + (1 - SrcA) * Dst`
	**/
	Invert;
	/**
		`Out = MIN( 1, Dst / (1 - Src) )`
	**/
	ColorDodge;
	/**
		`Out = Src <= 0.5 ? Dst - (1 - 2 * Src) * Dst * (1 - Dst) : Dst + (2 * Src - 1) * (D - Dst)`
		where `D = Dst <= 0.25 ? ((16 * Dst - 12) * Dst + 4) * Dst : SQRT( Dst )`
	**/
	SoftLight;
	/**
		`Out = Dst <= 0.5 ? 2 * Src * Dst : 1 - 2 * (1 - Src) * (1 - Dst)`
	**/
	Overlay;
	/**
		`Out = Src <= 0.5 ? 2 * Src * Dst : 1 - 2 * (1 - Src) * (1 - Dst)`
	**/
	HardLight;
	/**
		`Out = 1 - MIN( 1, (1 - Dst) / Src )`
	**/
	ColorBurn;
	/**
		`Out = ABS( Dst - Src )`
	**/
	Difference;
	/**
		`Out = 1 - ABS( 1 - Dst - Src )`
	**/
	Negation;
	/**
		`Out = MAX( Src, Dst )`, blended by `SrcA`
	**/
	Lighten;
	/**
		`Out = MIN( Src, Dst )`, blended by `SrcA`
	**/
	Darken;
}
