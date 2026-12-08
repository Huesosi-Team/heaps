package hxd.res;

import h2d.Tile;

/**
	Extended tile region used by `Atlas` to preserve atlas metadata such as
	rotation state, visual offsets, and logical frame dimensions.
**/
class AtlasTile extends Tile {

	/**
		Tells whether the frame was marked as rotated in the atlas descriptor.
	**/
	public var rotated : Bool = false;

	/**
		Horizontal offset recorded in the atlas entry.
	**/
	public var offsetX : Float = 0.;

	/**
		Vertical offset recorded in the atlas entry.
	**/
	public var offsetY : Float = 0.;

	/**
		Logical width of the uncropped frame in pixels.
	**/
	public var logicalWidth : Float = 0.;

	/**
		Logical height of the uncropped frame in pixels.
	**/
	public var logicalHeight : Float = 0.;

	override public function clone() : Tile {
		final t = new AtlasTile(null, x, y, width, height, dx, dy);

		@:privateAccess {
			t.innerTex = this.innerTex;
			t.u = this.u;
			t.v = this.v;
			t.u2 = this.u2;
			t.v2 = this.v2;
		}

		t.rotated = this.rotated;
		t.offsetX = this.offsetX;
		t.offsetY = this.offsetY;
		t.logicalWidth = this.logicalWidth;
		t.logicalHeight = this.logicalHeight;
		return t;
	}

}

private typedef AtlasEntry = {
	var t : AtlasTile;
	var width : Int;
	var height : Int;
};

/**
	Loads and indexes texture atlas resources, providing both alignment-aware tile lookup
	(`get`, `getAnim`) and frame lookup/query helpers (`exists`, `getFrameNames`,
	`getLogicalSize`, `getByPrefix`, `getNamesByPrefix`).

	Parsed entries and frame tables are lazily built on first access via `getContents`.
**/
class Atlas extends Resource {

	var contents : Map<String,Array<AtlasEntry>>;
	var frames : Map<String,Tile>;
	var logicalWidths : Map<String,Float>;
	var logicalHeights : Map<String,Float>;

	function tileAlign( t : h2d.Tile, halign : h2d.Flow.FlowAlign, valign : h2d.Flow.FlowAlign, width : Int, height : Int ) {
		if( halign == null ) halign = Left;
		if( valign == null ) valign = Top;
		var dx = 0, dy = 0;
		switch( halign ) {
		case Middle:
			dx = width >> 1;
		case Right:
			dx = width;
		default:
		}
		switch( valign ) {
		case Middle:
			dy = height >> 1;
		case Bottom:
			dy = height;
		default:
		}
		return t.sub(0, 0, t.width, t.height, t.dx - dx, t.dy - dy);
	}

	/**
		Returns the first tile registered under `name`, optionally aligned according
		to `horizontalAlign` and `verticalAlign`, or `null` if not found.
	**/
	public function get( name : String, ?horizontalAlign : h2d.Flow.FlowAlign, ?verticalAlign : h2d.Flow.FlowAlign ) : h2d.Tile {
		var c = getContents().get(name);
		if( c == null )
			return null;
		var entryItem = c[0];
		if( entryItem == null || entryItem.t == null )
			return null;
		if( horizontalAlign == null && verticalAlign == null )
			return entryItem.t;
		return tileAlign(entryItem.t, horizontalAlign, verticalAlign, entryItem.width, entryItem.height);
	}

	/**
		Returns all tiles for `name` (or the sole entry in the atlas when `name` is omitted),
		optionally aligned according to `horizontalAlign` and `verticalAlign`.
	**/
	public function getAnim( ?name : String, ?horizontalAlign : h2d.Flow.FlowAlign, ?verticalAlign : h2d.Flow.FlowAlign ) : Array<h2d.Tile> {
		if( name == null ) {
			var cont = getContents().keys();
			name = cont.next();
			if( cont.hasNext() )
				throw "Atlas has several items in it " + Lambda.array( contents );
		}
		var c = getContents().get(name);
		if( c == null )
			return null;
		return [
			for( entryItem in c )
				if( entryItem == null || entryItem.t == null ) null
				else if( horizontalAlign == null && verticalAlign == null ) entryItem.t
				else tileAlign(entryItem.t, horizontalAlign, verticalAlign, entryItem.width, entryItem.height)
		];
	}

	/**
		Tells whether `name` is present in the parsed atlas contents.
	**/
	public inline function exists( name : String ) : Bool {
		return getContents().exists(name);
	}

	/**
		Returns the logical width and height for `name` at `index`, falling back to recorded
		frame dimensions or `{ width : 0., height : 0. }` when unavailable.
	**/
	public inline function getLogicalSize( name : String, index : Int = 0 ) : { width : Float, height : Float } {
		getContents();
		final c = contents.get(name);
		if( c != null && index >= 0 && index < c.length && c[index] != null )
			return { width : c[index].width, height : c[index].height };

		final w = logicalWidths != null ? logicalWidths.get(name) : null;
		final h = logicalHeights != null ? logicalHeights.get(name) : null;
		return { width : w ?? 0., height : h ?? 0. };
	}

	/**
		Returns all sorted frame names indexed in the atlas.
	**/
	public function getFrameNames() : Array<String> {
		getContents();
		final result : Array<String> = [];
		for( name in frames.keys() )
			result.push(name);
		result.sort(Reflect.compare);
		return result;
	}

	/**
		Returns tiles whose frame names start with `prefix`, ordered by trailing numeric
		suffix and name, with optional `FlowAlign` alignment.
	**/
	public function getByPrefix( prefix : String, ?horizontalAlign : h2d.Flow.FlowAlign, ?verticalAlign : h2d.Flow.FlowAlign ) : Array<Tile> {
		getContents();
		final matched : Array<{ name : String, tile : Tile }> = [];

		for( name => tile in frames ) {
			if( StringTools.startsWith(name, prefix) ) {
				final outTile = (horizontalAlign != null || verticalAlign != null)
					? tileAlign(tile, horizontalAlign, verticalAlign, Std.int(logicalWidths.get(name) ?? tile.width), Std.int(logicalHeights.get(name) ?? tile.height))
					: tile;
				matched.push({ name : name, tile : outTile });
			}
		}

		matched.sort((a, b) -> compareFrameNames(a.name, b.name));
		return [for( m in matched ) m.tile];
	}

	/**
		Returns frame names starting with `prefix`, ordered by trailing numeric suffix and name.
	**/
	public function getNamesByPrefix( prefix : String ) : Array<String> {
		getContents();
		final result : Array<String> = [];

		for( name in frames.keys() ) {
			if( StringTools.startsWith(name, prefix) )
				result.push(name);
		}

		result.sort(compareFrameNames);
		return result;
	}

	static function compareFrameNames( a : String, b : String ) : Int {
		final na = extractTrailingNumber(a);
		final nb = extractTrailingNumber(b);

		if( na != null && nb != null ) {
			if( na < nb ) return -1;
			if( na > nb ) return 1;
		}

		if( a < b ) return -1;
		if( a > b ) return 1;
		return 0;
	}

	static function extractTrailingNumber( s : String ) : Null<Int> {
		var i = s.length - 1;
		var num = 0;
		var mult = 1;
		var found = false;

		while( i >= 0 ) {
			final c = s.charCodeAt(i);
			if( c < "0".code || c > "9".code ) break;

			num += (c - "0".code) * mult;
			mult *= 10;
			found = true;
			i--;
		}

		return found ? num : null;
	}

	/**
		Parses and caches the atlas resource entries and frame map on first call.
	**/
	public function getContents() {
		if( contents != null )
			return contents;

		contents = new Map();
		frames = new Map();
		logicalWidths = new Map();
		logicalHeights = new Map();

		var lines = entry.getText().split("\n");

		var basePath = entry.path.split("/");
		basePath.pop();
		var pageBasePath = basePath.join("/");
		if( pageBasePath.length > 0 ) pageBasePath += "/";

		while( lines.length > 0 ) {
			var line = StringTools.trim(lines.shift());
			if( line == "" ) continue;
			var scale = 1.;
			var file = hxd.res.Loader.currentInstance.load(pageBasePath + line).toTile();
			while( lines.length > 0 ) {
				if( lines[0].indexOf(":") < 0 ) break;
				var propLine = StringTools.trim(lines.shift()).split(": ");
				switch( propLine[0] ) {
				case "size":
					var wh = propLine[1].split(",");
					var w = Std.parseInt(wh[0]);
					if( w != null && w != 0 )
						scale = file.width / w;
				default:
				}
			}
			while( lines.length > 0 ) {
				var itemLine = StringTools.trim(lines.shift());
				if( itemLine == "" ) break;
				var prop = itemLine.split(": ");
				if( prop.length > 1 ) continue;
				var key = itemLine;
				var rotated = false;
				var tileX = 0, tileY = 0, tileW = 0, tileH = 0, tileDX = 0, tileDY = 0, origW = 0, origH = 0, index = 0;
				while( lines.length > 0 ) {
					var subLine = StringTools.trim(lines.shift());
					var subProp = subLine.split(": ");
					if( subProp.length == 1 ) {
						lines.unshift(subLine);
						break;
					}
					var v = subProp[1];
					switch( subProp[0] ) {
					case "rotate":
						rotated = (v == "true");
					case "xy":
						var vals = v.split(",");
						tileX = Std.parseInt(vals[0]);
						tileY = Std.parseInt(StringTools.trim(vals[1]));
					case "size":
						var vals = v.split(",");
						tileW = Std.parseInt(vals[0]);
						tileH = Std.parseInt(StringTools.trim(vals[1]));
					case "offset":
						var vals = v.split(",");
						tileDX = Std.parseInt(vals[0]);
						tileDY = Std.parseInt(vals[1]);
					case "orig":
						var vals = v.split(",");
						origW = Std.parseInt(vals[0]);
						origH = Std.parseInt(vals[1]);
					case "index":
						index = Std.parseInt(v);
						if( index == null || index < 0 ) index = 0;
					default:
						trace("Unknown prop " + subProp[0]);
					}
				}

				if( rotated )
					throw "Rotation not supported in atlas: " + key;

				// offset is bottom-relative
				tileDY = origH - (tileH + tileDY);

				var subTile = file.sub(Std.int(tileX * scale), Std.int(tileY * scale), Std.int(tileW * scale), Std.int(tileH * scale), tileDX, tileDY);
				if( scale != 1 ) subTile.scaleToSize(tileW, tileH);

				final t = new AtlasTile(null, subTile.x, subTile.y, subTile.width, subTile.height, subTile.dx, subTile.dy);
				@:privateAccess {
					t.innerTex = subTile.getTexture();
					t.u = subTile.u;
					t.v = subTile.v;
					t.u2 = subTile.u2;
					t.v2 = subTile.v2;
				}
				t.rotated = rotated;
				t.offsetX = tileDX;
				t.offsetY = tileDY;
				t.logicalWidth = origW > 0 ? origW : tileW;
				t.logicalHeight = origH > 0 ? origH : tileH;

				var tl = contents.get(key);
				if( tl == null ) {
					tl = [];
					contents.set(key, tl);
				}
				tl[index] = { t : t, width : origW, height : origH };

				final frameKey = tl.length > 1 ? '${key}_${index}' : key;
				frames.set(frameKey, t);
				logicalWidths.set(frameKey, t.logicalWidth);
				logicalHeights.set(frameKey, t.logicalHeight);
			}
		}

		// remove first element if index started at 1 instead of 0
		for( tl in contents )
			if( tl.length > 1 && tl[0] == null ) tl.shift();
		return contents;
	}

}