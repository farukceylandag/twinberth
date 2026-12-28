#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod engine;
mod update;

use std::sync::atomic::{AtomicUsize, Ordering};

use tauri::{Manager, State, WindowEvent};

/// Changes in progress. The window cannot be closed while there are any.
#[derive(Default)]
struct Changes(AtomicUsize);

#[tauri::command]
async fn engine(
    app: tauri::AppHandle,
    changes: State<'_, Changes>,
    request: engine::Request,
) -> Result<serde_json::Value, String> {
    let resources = app.path().resource_dir().map_err(|error| error.to_string())?;
    let counted = usize::from(request.changes_something());
    changes.0.fetch_add(counted, Ordering::SeqCst);
    let answer = tauri::async_runtime::spawn_blocking(move || engine::call(&resources, &request)).await;
    changes.0.fetch_sub(counted, Ordering::SeqCst);
    answer.map_err(|error| error.to_string())?
}

fn main() {
    tauri::Builder::default()
        .plugin(tauri_plugin_updater::Builder::new().build())
        .manage(Changes::default())
        .invoke_handler(tauri::generate_handler![engine, update::update_check, update::update_install])
        .on_window_event(|window, event| {
            if let WindowEvent::CloseRequested { api, .. } = event {
                if window.state::<Changes>().0.load(Ordering::SeqCst) > 0 {
                    api.prevent_close();
                }
            }
        })
        .run(tauri::generate_context!())
        .expect("the window could not be opened");
}
