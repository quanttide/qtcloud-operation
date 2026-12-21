use clap::{Parser, Subcommand};

use qtcloud_operation_cli::{api, auth, commands};

/// 量潮产品运营云 CLI（对齐 provider Feedback 模型）
#[derive(Parser)]
#[command(name = "qtcloud-operation", version, about)]
struct Cli {
    /// Provider API 地址（默认生产网关；本地联调时覆盖）
    #[arg(
        long,
        global = true,
        default_value = "https://api.quanttide.com/qtcloud-operation"
    )]
    base_url: String,

    /// 访问令牌；缺省复用 qtcloud-auth 登录态，也可用环境变量 QTCLOUD_TOKEN
    #[arg(long, global = true, env = "QTCLOUD_TOKEN")]
    token: Option<String>,

    #[command(subcommand)]
    command: Commands,
}

#[derive(Subcommand)]
enum Commands {
    /// 打印版本信息
    Version,
    /// 反馈管理
    Feedback {
        #[command(subcommand)]
        cmd: commands::feedback::FeedbackCmd,
    },
    /// 用户故事管理
    Story {
        #[command(subcommand)]
        cmd: commands::story::StoryCmd,
    },
    /// 反馈—用户故事关联管理
    Relation {
        #[command(subcommand)]
        cmd: commands::relation::RelationCmd,
    },
    /// 用户故事地图管理
    Map {
        #[command(subcommand)]
        cmd: commands::map::MapCmd,
    },
    /// 质检规则管理
    Rule {
        #[command(subcommand)]
        cmd: commands::rule::RuleCmd,
    },
}

fn main() {
    let cli = Cli::parse();
    let token = cli.token.or_else(|| auth::stored_token(&cli.base_url));
    let api = api::ApiClient::new(&cli.base_url, token);

    let output = match cli.command {
        Commands::Version => Ok(format!("qtcloud-operation {}", env!("CARGO_PKG_VERSION"))),
        Commands::Feedback { cmd } => commands::feedback::run(&api, cmd),
        Commands::Story { cmd } => commands::story::run(&api, cmd),
        Commands::Relation { cmd } => commands::relation::run(&api, cmd),
        Commands::Map { cmd } => commands::map::run(&api, cmd),
        Commands::Rule { cmd } => commands::rule::run(&api, cmd),
    };

    match output {
        Ok(text) => println!("{text}"),
        Err(e) => {
            eprintln!("错误：{e}");
            std::process::exit(1);
        }
    }
}
