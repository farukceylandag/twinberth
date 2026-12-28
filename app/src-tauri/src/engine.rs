//! Calls the PowerShell engine. The page can only ask for the requests listed here.

use std::os::windows::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::Command;

use serde::Deserialize;

const CREATE_NO_WINDOW: u32 = 0x0800_0000;

#[derive(Deserialize)]
#[serde(tag = "action", rename_all = "lowercase", rename_all_fields = "camelCase")]
pub enum Request {
    Check,
    List,
    Create {
        name: String,
        command: String,
        share_history_with: String,
        share_rules_with: String,
        color: u16,
        #[serde(default)]
        icon_data: String,
    },
    /// No `iconData` keeps the picture, an empty one brings the original icon back.
    Edit {
        id: String,
        name: String,
        command: String,
        color: u16,
        #[serde(default)]
        icon_data: Option<String>,
    },
    Releases,
    /// The Claude Code account of one app; `main` is the regular Claude Desktop.
    Account {
        id: String,
    },
    Connect {
        id: String,
    },
    Open {
        id: String,
    },
    Update {
        id: String,
    },
    Repair {
        id: String,
    },
    Remove {
        id: String,
        delete_config: bool,
    },
}

impl Request {
    pub fn changes_something(&self) -> bool {
        // Open can rebuild the app first, when the person accepts the offered update.
        !matches!(
            self,
            Request::Check | Request::List | Request::Releases | Request::Account { .. }
        )
    }

    /// The picture travels in a file: it is far longer than a command line may be.
    fn icon_data(&self) -> &str {
        match self {
            Request::Create { icon_data, .. } => icon_data,
            Request::Edit {
                icon_data: Some(data), ..
            } => data,
            _ => "",
        }
    }

    /// Values are joined to their parameter with ':', so one starting with '-' is never read as a parameter.
    fn arguments(&self) -> Vec<String> {
        let action = |name: &str| vec!["-Action".to_string(), name.to_string()];
        let with_id = |name: &str, id: &str| {
            let mut args = action(name);
            args.push(format!("-Id:{id}"));
            args
        };
        match self {
            Request::Check => action("check"),
            Request::List => action("list"),
            Request::Create {
                name,
                command,
                share_history_with,
                share_rules_with,
                color,
                ..
            } => {
                let mut args = action("create");
                args.push(format!("-Name:{name}"));
                args.push(format!("-Color:{color}"));
                for (parameter, value) in [
                    ("Command", command),
                    ("ShareHistoryWith", share_history_with),
                    ("ShareRulesWith", share_rules_with),
                ] {
                    if !value.is_empty() {
                        args.push(format!("-{parameter}:{value}"));
                    }
                }
                args
            }
            Request::Account { id } => with_id("account", id),
            Request::Connect { id } => with_id("connect", id),
            Request::Open { id } => with_id("open", id),
            Request::Update { id } => with_id("update", id),
            Request::Repair { id } => with_id("repair", id),
            Request::Edit {
                id,
                name,
                command,
                color,
                icon_data,
            } => {
                let mut args = with_id("edit", id);
                args.push(format!("-Name:{name}"));
                args.push(format!("-Color:{color}"));
                if !command.is_empty() {
                    args.push(format!("-Command:{command}"));
                }
                if icon_data.as_deref() == Some("") {
                    args.push("-OriginalIcon".to_string());
                }
                args
            }
            // Opened here, never handed to the engine.
            Request::Releases => Vec::new(),
            Request::Remove { id, delete_config } => {
                let mut args = with_id("remove", id);
                if *delete_config {
                    args.push("-DeleteConfig".to_string());
                }
                args
            }
        }
    }
}

/// Windows PowerShell cannot read the `\\?\` form of a path.
fn plain_path(path: &Path) -> PathBuf {
    let text = path.to_string_lossy();
    PathBuf::from(text.strip_prefix(r"\\?\").unwrap_or(&text))
}

/// The one address the app ever opens; the page cannot choose another.
const RELEASES: &str = "https://github.com/farukceylandag/twinberth/releases";

pub fn call(resources: &Path, request: &Request) -> Result<serde_json::Value, String> {
    let windows = std::env::var("SystemRoot").map_err(|_| "SystemRoot is not set".to_string())?;
    if matches!(request, Request::Releases) {
        Command::new(format!(r"{windows}\explorer.exe"))
            .arg(RELEASES)
            .spawn()
            .map_err(|error| format!("The page could not be opened: {error}"))?;
        return Ok(serde_json::json!({ "ok": true, "code": "ok", "message": "", "data": null }));
    }
    let mut arguments = request.arguments();
    let picture = match request.icon_data() {
        "" => None,
        data => Some(write_picture(data)?),
    };
    if let Some(file) = &picture {
        arguments.push(format!("-IconDataFile:{}", file.display()));
    }
    let output = Command::new(format!(r"{windows}\System32\WindowsPowerShell\v1.0\powershell.exe"))
        .args(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File"])
        .arg(plain_path(&resources.join("engine").join("twinberth.ps1")))
        .args(arguments)
        // Inherited from PowerShell 7 it would hide the Windows modules the engine needs.
        .env_remove("PSModulePath")
        .creation_flags(CREATE_NO_WINDOW)
        .output();
    if let Some(file) = &picture {
        let _ = std::fs::remove_file(file);
    }
    let output = output.map_err(|error| format!("PowerShell could not be started: {error}"))?;

    serde_json::from_slice(&output.stdout).map_err(|_| {
        let details = String::from_utf8_lossy(&output.stderr);
        format!("The engine gave no answer. {}", details.trim())
    })
}

/// Writes the base64 text of a picture to a new temporary file.
fn write_picture(data: &str) -> Result<PathBuf, String> {
    let stamp = std::time::UNIX_EPOCH.elapsed().map_or(0, |time| time.as_nanos());
    let file = std::env::temp_dir().join(format!("twinberth-icon-{}-{stamp}.txt", std::process::id()));
    std::fs::write(&file, data).map_err(|error| format!("The picture could not be saved: {error}"))?;
    Ok(file)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn arguments(json: &str) -> Vec<String> {
        serde_json::from_str::<Request>(json).expect("a valid request").arguments()
    }

    #[test]
    fn a_value_can_never_become_a_parameter() {
        let args = arguments(
            r#"{"action":"create","name":"-DeleteConfig \"x\"","command":"","shareHistoryWith":"main","shareRulesWith":"","color":200}"#,
        );
        assert_eq!(
            args,
            [
                "-Action",
                "create",
                "-Name:-DeleteConfig \"x\"",
                "-Color:200",
                "-ShareHistoryWith:main"
            ]
        );
    }

    #[test]
    fn only_listed_requests_are_accepted() {
        assert!(serde_json::from_str::<Request>(r#"{"action":"adopt"}"#).is_err());
        assert!(serde_json::from_str::<Request>(r#"{"action":"remove"}"#).is_err());
    }

    #[test]
    fn config_is_deleted_only_when_asked() {
        assert_eq!(
            arguments(r#"{"action":"remove","id":"Work","deleteConfig":false}"#),
            ["-Action", "remove", "-Id:Work"]
        );
        assert_eq!(
            arguments(r#"{"action":"remove","id":"Work","deleteConfig":true}"#),
            ["-Action", "remove", "-Id:Work", "-DeleteConfig"]
        );
    }

    #[test]
    fn a_picture_never_goes_on_the_command_line() {
        let request: Request =
            serde_json::from_str(r#"{"action":"edit","id":"Work","name":"Office","command":"","color":0,"iconData":"aGk="}"#)
                .expect("a valid request");
        assert_eq!(
            request.arguments(),
            ["-Action", "edit", "-Id:Work", "-Name:Office", "-Color:0"]
        );
        assert_eq!(request.icon_data(), "aGk=");
        assert!(request.changes_something());
    }

    #[test]
    fn an_edit_says_whether_the_picture_stays() {
        assert_eq!(
            arguments(r#"{"action":"edit","id":"Work","name":"Office","command":"work","color":200}"#),
            ["-Action", "edit", "-Id:Work", "-Name:Office", "-Color:200", "-Command:work"]
        );
        assert_eq!(
            arguments(r#"{"action":"edit","id":"Work","name":"Office","command":"","color":0,"iconData":""}"#),
            ["-Action", "edit", "-Id:Work", "-Name:Office", "-Color:0", "-OriginalIcon"]
        );
    }

    #[test]
    fn the_releases_page_is_not_an_engine_request() {
        assert!(!serde_json::from_str::<Request>(r#"{"action":"releases"}"#)
            .expect("a valid request")
            .changes_something());
    }

    #[test]
    fn looking_at_an_account_changes_nothing() {
        assert_eq!(
            arguments(r#"{"action":"account","id":"main"}"#),
            ["-Action", "account", "-Id:main"]
        );
        assert!(!serde_json::from_str::<Request>(r#"{"action":"account","id":"main"}"#)
            .expect("a valid request")
            .changes_something());
    }

    #[test]
    fn the_long_path_prefix_is_dropped() {
        assert_eq!(plain_path(Path::new(r"\\?\C:\a b")), PathBuf::from(r"C:\a b"));
    }
}
