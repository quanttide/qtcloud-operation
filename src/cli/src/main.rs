use clap::Parser;

/// 量潮产品运营命令行工具
#[derive(Parser)]
#[command(name = "qtcloud-operation", version, about)]
struct Cli {}

fn main() {
    let _cli = Cli::parse();
    println!("qtcloud-operation：命令清单待定，见 ROADMAP.md");
}
