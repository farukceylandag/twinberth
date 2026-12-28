//! Looks for a newer release and installs it. Installed only if signed with the maintainer's key.

use std::sync::atomic::Ordering;

use serde::Serialize;
use tauri::{AppHandle, State};
use tauri_plugin_updater::{Update, UpdaterExt};

use crate::Changes;

#[derive(Serialize)]
pub struct Release {
    version: String,
    notes: String,
}

async fn newer(app: &AppHandle) -> Result<Option<Update>, String> {
    let updater = app.updater().map_err(|error| error.to_string())?;
    updater.check().await.map_err(|error| error.to_string())
}

#[tauri::command]
pub async fn update_check(app: AppHandle) -> Result<Option<Release>, String> {
    Ok(newer(&app).await?.map(|update| Release {
        version: update.version.clone(),
        notes: update.body.clone().unwrap_or_default(),
    }))
}

#[tauri::command]
pub async fn update_install(app: AppHandle, changes: State<'_, Changes>) -> Result<(), String> {
    // The installer replaces the engine, so it never runs while the engine is working.
    if changes.0.fetch_add(1, Ordering::SeqCst) > 0 {
        changes.0.fetch_sub(1, Ordering::SeqCst);
        return Err("Wait for the running change to finish.".to_string());
    }
    let installed = async {
        let Some(update) = newer(&app).await? else {
            return Ok(());
        };
        update
            .download_and_install(|_, _| {}, || {})
            .await
            .map_err(|error| error.to_string())
    }
    .await;
    changes.0.fetch_sub(1, Ordering::SeqCst);
    installed?;
    app.restart()
}
