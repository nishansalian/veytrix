use std::fs;
use std::process::Command;

fn read_os_name() -> String {
    if let Ok(content) = fs::read_to_string("/etc/os-release") {
        for line in content.lines() {
            if let Some(val) = line.strip_prefix("PRETTY_NAME=") {
                return val.trim_matches('"').to_string();
            }
        }
    }
    "Veytrix OS".to_string()
}

fn read_cmd(cmd: &str, args: &[&str]) -> String {
    Command::new(cmd)
        .args(args)
        .output()
        .ok()
        .filter(|o| o.status.success())
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .unwrap_or_else(|| "unknown".to_string())
}

fn main() {
    let os_name = read_os_name();
    let kernel = read_cmd("uname", &["-r"]);
    let arch = read_cmd("uname", &["-m"]);

    println!("========================================");
    println!("         WELCOME TO {}", os_name.to_uppercase());
    println!("========================================");
    println!();
    println!("  Kernel : {kernel}");
    println!("  Arch   : {arch}");
    println!();
    println!("  Useful commands:");
    println!("    veyinfo   - System info & ASCII logo");
    println!("    veytop    - CPU, memory & processes");
    println!("    veyhw     - Hardware summary");
    println!("    veycore   - Native core info");
    println!();
    println!("  Tip: Open GNOME Software to install apps via Flathub.");
    println!("========================================");
}
