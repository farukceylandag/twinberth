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
    },
    Open { id: String },
    Update { id: String },
    Repair { id: String },
    Remove { id: String, delete_config: bool },
}

impl Request {
    pub fn changes_something(&self) -> bool {
        !matches!(self, Request::Check | Request::List | Request::Open { .. })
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
            Request::Create { name, command, share_history_with, share_rules_with, color } => {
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
            Request::Open { id } => with_id("open", id),
            Request::Update { id } => with_id("update", id),
            Request::Repair { id } => with_id("repair", id),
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

pub fn call(resources: &Path, request: &Request) -> Result<serde_json::Value, String> {
    let windows = std::env::var("SystemRoot").map_err(|_| "SystemRoot is not set".to_string())?;
    let output = Command::new(format!(r"{windows}\System32\WindowsPowerShell\v1.0\powershell.exe"))
        .args(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File"])
        .arg(plain_path(&resources.join("engine").join("twinberth.ps1")))
        .args(request.arguments())
        // Inherited from PowerShell 7 it would hide the Windows modules the engine needs.
        .env_remove("PSModulePath")
        .creation_flags(CREATE_NO_WINDOW)
        .output()
        .map_err(|error| format!("PowerShell could not be started: {error}"))?;

    serde_json::from_slice(&output.stdout).map_err(|_| {
        let details = String::from_utf8_lossy(&output.stderr);
        format!("The engine gave no answer. {}", details.trim())
    })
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
            ["-Action", "create", "-Name:-DeleteConfig \"x\"", "-Color:200", "-ShareHistoryWith:main"]
        );
    }

    #[test]
    fn only_listed_requests_are_accepted() {
        assert!(serde_json::from_str::<Request>(r#"{"action":"adopt"}"#).is_err());
        assert!(serde_json::from_str::<Request>(r#"{"action":"remove"}"#).is_err());
    }

    #[test]
    fn config_is_deleted_only_when_asked() {
        assert_eq!(arguments(r#"{"action":"remove","id":"Work","deleteConfig":false}"#), ["-Action", "remove", "-Id:Work"]);
        assert_eq!(
            arguments(r#"{"action":"remove","id":"Work","deleteConfig":true}"#),
            ["-Action", "remove", "-Id:Work", "-DeleteConfig"]
        );
    }

    #[test]
    fn the_long_path_prefix_is_dropped() {
        assert_eq!(plain_path(Path::new(r"\\?\C:\a b")), PathBuf::from(r"C:\a b"));
    }
}
