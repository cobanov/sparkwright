// Validate the library as WGSL, then emit its scalar expression subset for Godot.
// No shader text or file paths are accepted from individual effects.
use naga::valid::{Capabilities, ValidationFlags, Validator};
use std::{env, fs, path::Path};

fn main() {
    let dir = Path::new(env!("CARGO_MANIFEST_DIR"));
    let source = fs::read_to_string(dir.join("forms.wgsl")).unwrap();
    let module = naga::front::wgsl::parse_str(&source)
        .unwrap_or_else(|e| panic!("{}", e.emit_to_string(&source)));
    Validator::new(ValidationFlags::all(), Capabilities::empty())
        .validate(&module)
        .unwrap();
    let mut out = String::from("// Generated from tools/form-math/forms.wgsl. Do not edit.\n");
    for line in source.lines() {
        let s = line.trim();
        if let Some(header) = s.strip_prefix("fn ") {
            let (name, args) = header
                .strip_suffix(") -> f32 {")
                .unwrap()
                .split_once('(')
                .unwrap();
            let params = args
                .split(", ")
                .map(|arg| format!("float {}", arg.strip_suffix(": f32").unwrap()))
                .collect::<Vec<_>>()
                .join(", ");
            out.push_str(&format!("float {name}({params}) {{\n"));
        } else if s.starts_with("return ") || s.starts_with("let ") {
            assert!(s.ends_with(';'));
            out.push_str(&format!("    {}\n", s.replacen("let ", "float ", 1)));
        } else {
            assert!(
                s == "}" || s.is_empty() || s.starts_with("//"),
                "unsupported WGSL: {s}"
            );
            out.push_str(&format!("{s}\n"));
        }
    }
    let file = dir.join("../../addons/sparkwright/forms/math.gdshaderinc");
    if env::args().any(|arg| arg == "--check") {
        assert_eq!(
            fs::read_to_string(file).unwrap(),
            out,
            "regenerate math.gdshaderinc"
        );
    } else {
        fs::write(file, out).unwrap();
    }
}
