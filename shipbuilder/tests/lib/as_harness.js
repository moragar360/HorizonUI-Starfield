// Purpose: run the ship builder's ActionScript classes under Node, so a test can drive the
//    real movie code (HsbBrowser, parts of HorizonShipBuilder and HsbAssign) with a toy game.
// Inputs: the path of one .as file. Outputs: the class's static members, its field
//    defaults, and a factory that binds every method to a plain object.
// Dependencies: Node only. No Flash player and no compiler. The conversion covers the
//    subset of ActionScript 3 these files use: typed vars and parameters, typed catches
//    (a class or "*"),
//    "as" casts, "is Array" and "is String", int() and uint(), getters, and static members
//    reached without a qualifier. Anything on screen (text fields, graphics) is stubbed by
//    the test, not here.
// Author: Moragar. Last modified: 2026-12-10.
"use strict";

const fs = require("fs");

// Splits source into code and string-literal segments and drops comments, so the
// conversion never rewrites the inside of a string. A regular expression literal
// is kept with the code around it; these files have none that contains a quote
// or a comment mark.
function segments(text) {
	const out = [];
	let code = "";
	let i = 0;
	const n = text.length;
	while (i < n) {
		const ch = text[i];
		const next = i + 1 < n ? text[i + 1] : "";
		if (ch === "/" && next === "/") {
			while (i < n && text[i] !== "\n") i++;
			continue;
		}
		if (ch === "/" && next === "*") {
			const end = text.indexOf("*/", i + 2);
			i = end < 0 ? n : end + 2;
			continue;
		}
		if (ch === "\"" || ch === "'") {
			let j = i + 1;
			while (j < n && text[j] !== ch) {
				if (text[j] === "\\") j++;
				j++;
			}
			if (code.length > 0) { out.push({ code: true, text: code }); code = ""; }
			out.push({ code: false, text: text.substring(i, j + 1) });
			i = j + 1;
			continue;
		}
		code += ch;
		i++;
	}
	if (code.length > 0) out.push({ code: true, text: code });
	return out;
}

function stripComments(text) {
	return segments(text).map((s) => s.text).join("");
}

// The index just past the bracket that closes the one at open, skipping strings.
function matchClose(text, open, openCh, closeCh) {
	let depth = 0;
	let i = open;
	while (i < text.length) {
		const ch = text[i];
		if (ch === "\"" || ch === "'") {
			let j = i + 1;
			while (j < text.length && text[j] !== ch) {
				if (text[j] === "\\") j++;
				j++;
			}
			i = j + 1;
			continue;
		}
		if (ch === openCh) depth++;
		else if (ch === closeCh) {
			depth--;
			if (depth === 0) return i + 1;
		}
		i++;
	}
	throw new Error("unbalanced " + openCh);
}

// The index of the semicolon that ends the statement starting at from, skipping
// strings; the end of the text when there is none.
function endOfStatement(text, from) {
	let i = from;
	while (i < text.length) {
		const ch = text[i];
		if (ch === "\"" || ch === "'") {
			let j = i + 1;
			while (j < text.length && text[j] !== ch) {
				if (text[j] === "\\") j++;
				j++;
			}
			i = j + 1;
			continue;
		}
		if (ch === ";") return i;
		i++;
	}
	return text.length;
}

function splitTop(text) {
	const out = [];
	let depth = 0;
	let cur = "";
	for (let i = 0; i < text.length; i++) {
		const ch = text[i];
		if (ch === "\"" || ch === "'") {
			let j = i + 1;
			while (j < text.length && text[j] !== ch) {
				if (text[j] === "\\") j++;
				j++;
			}
			cur += text.substring(i, j + 1);
			i = j;
			continue;
		}
		if (ch === "(" || ch === "[" || ch === "{") depth++;
		else if (ch === ")" || ch === "]" || ch === "}") depth--;
		if (ch === "," && depth === 0) { out.push(cur); cur = ""; continue; }
		cur += ch;
	}
	if (cur.trim().length > 0) out.push(cur);
	return out;
}

// "param1:String = null" -> "param1 = null".
function plainParams(text) {
	return splitTop(text).map((p) => {
		const m = /^\s*(\.\.\.)?\s*(\w+)\s*(?::\s*(?:\*|[\w.]+))?\s*(=\s*[\s\S]+)?$/.exec(p);
		if (!m) throw new Error("parameter not understood: " + p);
		return (m[1] || "") + m[2] + (m[3] ? " " + m[3].trim() : "");
	}).join(", ");
}

function defaultFor(type) {
	if (type === "int" || type === "uint") return "0";
	if (type === "Number") return "NaN";
	if (type === "Boolean") return "false";
	return null;
}

// Converts one function body. Typed locals get the ActionScript default of their type
// at the top of the function, because ActionScript hoists a local with that default.
function convertBody(body) {
	const tops = {};
	const parts = segments(body).map((seg) => {
		if (!seg.code) return seg.text;
		let t = seg.text;
		t = t.replace(/\bcatch\s*\(\s*(\w+)\s*:\s*(?:\*|[\w.]+)\s*\)/g, "catch($1)");
		t = t.replace(/\bfor\s+each\s*\(\s*var\s+(\w+)\s*(?::\s*(?:\*|[\w.]+))?\s+in\s+/g, "for(var $1 of __values(");
		t = t.replace(/\bvar\s+(\w+)\s*:\s*(\*|[\w.]+)/g, (all, name, type) => {
			const d = defaultFor(type);
			if (d !== null && tops[name] === undefined) tops[name] = d;
			return "var " + name;
		});
		t = t.replace(/\s+as\s+[A-Z]\w*\b/g, "");
		t = t.replace(/((?:[\w.]|\[[^\]]*\])+)\s+is\s+Array\b/g, "Array.isArray($1)");
		t = t.replace(/((?:[\w.]|\[[^\]]*\])+)\s+is\s+String\b/g, "(typeof $1 === \"string\")");
		t = t.replace(/(^|[^\w.])int\(/g, "$1__int(");
		t = t.replace(/(^|[^\w.])uint\(/g, "$1__uint(");
		t = t.replace(/\bsuper\s*\(/g, "this.__super(");
		return t;
	});
	let text = parts.join("");
	// Function literals: "function(a:Object, b:Object):int" -> "function(a, b)".
	let at = 0;
	let out = "";
	const re = /\bfunction\s*\(/g;
	let m;
	while ((m = re.exec(text)) !== null) {
		const open = m.index + m[0].length - 1;
		const close = matchClose(text, open, "(", ")");
		const tail = /^\s*:\s*(?:\*|[\w.]+)/.exec(text.substring(close));
		out += text.substring(at, open) + "(" + plainParams(text.substring(open + 1, close - 1)) + ")";
		at = close + (tail ? tail[0].length : 0);
		re.lastIndex = at;
	}
	out += text.substring(at);
	// A "for each" head was opened with "__values(" and needs its closing bracket.
	out = out.replace(/for\(var (\w+) of __values\(([^)]*)\)/g, "for(var $1 of __values($2))");
	const head = Object.keys(tops).map((name) => "var " + name + " = " + tops[name] + ";").join(" ");
	return head + "\n" + out;
}

// Purpose: read one class. Inputs: the file path. Outputs: {name, statics, fields,
//    methods, getters}, each method as {params, body, isStatic}. Dependencies: none.
function parseClass(file) {
	const text = stripComments(fs.readFileSync(file, "utf8").replace(/\r\n/g, "\n"));
	const head = /\bclass\s+(\w+)[^{]*\{/.exec(text);
	if (!head) throw new Error("no class in " + file);
	const start = head.index + head[0].length - 1;
	const end = matchClose(text, start, "{", "}");
	const body = text.substring(start + 1, end - 1);
	const methods = {};
	const getters = {};
	let rest = "";
	let at = 0;
	const re = /(?:override\s+)?(?:private|internal|public|protected)\s+(?:override\s+)?(static\s+)?function\s+(get\s+|set\s+)?(\w+)\s*\(/g;
	let m;
	while ((m = re.exec(body)) !== null) {
		const open = m.index + m[0].length - 1;
		const close = matchClose(body, open, "(", ")");
		const brace = body.indexOf("{", close);
		const stop = matchClose(body, brace, "{", "}");
		const item = { params: plainParams(body.substring(open + 1, close - 1)), body: body.substring(brace + 1, stop - 1), isStatic: Boolean(m[1]) };
		if (m[2] && m[2].trim() === "get") getters[m[3]] = item;
		else if (!m[2]) methods[m[3]] = item;
		rest += body.substring(at, m.index);
		at = stop;
		re.lastIndex = stop;
	}
	rest += body.substring(at);
	const fields = [];
	const fre = /(?:private|internal|public|protected)\s+(static\s+)?(var|const)\s+(\w+)\s*:\s*(\*|[\w.]+)\s*(=|;)/g;
	while ((m = fre.exec(rest)) !== null) {
		let init = null;
		if (m[5] === "=") {
			// The initial value ends at the first semicolon that is not inside a string.
			const from = m.index + m[0].length;
			const stop = endOfStatement(rest, from);
			init = rest.substring(from, stop).trim();
			fre.lastIndex = stop + 1;
		}
		fields.push({ isStatic: Boolean(m[1]), name: m[3], type: m[4], init: init });
	}
	return { name: head[1], methods, getters, fields };
}

function own(obj, key) {
	return Object.prototype.hasOwnProperty.call(obj, key);
}

function baseEnv(extra) {
	const env = {
		__int: (v) => { const n = Number(v); return isFinite(n) ? (n < 0 ? Math.ceil(n) : Math.floor(n)) | 0 : 0; },
		__uint: (v) => { const n = Number(v); return isFinite(n) ? n >>> 0 : 0; },
		__values: (o) => (o == null ? [] : Object.keys(o).map((k) => o[k])),
		clock: 0,
		getTimer: function () { return env.clock; },
	};
	Object.assign(env, extra || {});
	return env;
}

function compile(env, name, item) {
	const src = "with(ENV){ return function " + name + "(" + item.params + "){" + convertBody(item.body) + "\n}; }";
	try {
		return new Function("ENV", src)(env);
	} catch (err) {
		throw new Error("cannot convert " + name + ": " + err.message);
	}
}

// Purpose: load a class into an environment. Inputs: the file and the environment
//    (other classes, stubs, getTimer). Outputs: {statics, create()}; create returns a
//    new object with the field defaults and every instance method bound by "this".
//    The constructor is not run: a test sets the fields the constructor would.
function loadClass(file, env) {
	const cls = parseClass(file);
	const statics = {};
	env[cls.name] = statics;
	for (const f of cls.fields) {
		if (!f.isStatic) continue;
		const value = f.init === null ? null : new Function("ENV", "with(ENV){ with(ENV." + cls.name + "){ return (" + convertBody(f.init).trim() + "); } }")(env);
		statics[f.name] = value;
	}
	const scope = Object.create(env);
	const names = Object.keys(cls.methods);
	const proto = {};
	// Static members are reachable without a qualifier, as inside the class.
	const inner = new Proxy(scope, {
		has: (t, key) => typeof key === "string" && (own(statics, key) || own(env, key)),
		get: (t, key) => (typeof key === "string" && own(statics, key) ? statics[key] : env[key]),
		set: (t, key, value) => { if (own(statics, key)) statics[key] = value; else env[key] = value; return true; },
	});
	// A method this subset cannot convert is reported when it is called, not at load,
	// so a test that never reaches it still runs.
	const failed = [];
	const convert = (name, item) => {
		try {
			return compile(inner, name, item);
		} catch (err) {
			failed.push(name);
			return function () { throw err; };
		}
	};
	for (const name of names) {
		const item = cls.methods[name];
		const fn = convert(name, item);
		if (item.isStatic) statics[name] = fn;
		else proto[name] = fn;
	}
	for (const name of Object.keys(cls.getters)) {
		Object.defineProperty(proto, name, { get: convert(name, cls.getters[name]), configurable: true });
	}
	function create() {
		const obj = Object.create(proto);
		for (const f of cls.fields) {
			if (f.isStatic) continue;
			if (f.init === null) {
				const d = defaultFor(f.type);
				obj[f.name] = d === null ? null : new Function("return " + d)();
			} else {
				obj[f.name] = new Function("ENV", "with(ENV){ return (" + convertBody(f.init).trim() + "); }")(inner);
			}
		}
		return obj;
	}
	return { name: cls.name, statics, proto, create, failed, has: (name) => name in proto || name in statics };
}

module.exports = { baseEnv, loadClass, parseClass };
