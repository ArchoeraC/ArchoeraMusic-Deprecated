use crate::downloader::{DownloadTask, Downloader};
use crate::error::{DownloadError, Result};
use crate::models::{DownloadInfo, DownloadProgress, DownloadStatus, Quality};
use log::{error, info};
use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::Arc;
use tokio::sync::{mpsc, Mutex};
use tokio::task::JoinHandle;

pub struct DownloadManager {
    save_directory: PathBuf,
    tasks: Arc<Mutex<HashMap<String, DownloadTask>>>,
    progress_tx: mpsc::Sender<DownloadProgress>,
    progress_rx: Arc<Mutex<mpsc::Receiver<DownloadProgress>>>,
    handles: Arc<Mutex<HashMap<String, JoinHandle<Result<()>>>>>,
    max_concurrent: usize,
}

impl DownloadManager {
    pub fn new(save_directory: PathBuf) -> Self {
        let (progress_tx, progress_rx) = mpsc::channel(100);
        
        Self {
            save_directory,
            tasks: Arc::new(Mutex::new(HashMap::new())),
            progress_tx,
            progress_rx: Arc::new(Mutex::new(progress_rx)),
            handles: Arc::new(Mutex::new(HashMap::new())),
            max_concurrent: 5,
        }
    }

    pub fn set_max_concurrent(&mut self, max: usize) {
        self.max_concurrent = max;
    }

    pub async fn add_task(
        &self,
        id: String,
        url: String,
        metadata: DownloadInfo,
        quality: Quality,
    ) -> Result<()> {
        let mut tasks = self.tasks.lock().await;
        
        if tasks.contains_key(&id) {
            return Err(DownloadError::DuplicateTask(id));
        }

        let save_path = self.save_directory.join(format!("{}.mp3", id));
        
        let task = DownloadTask {
            id: id.clone(),
            url,
            save_path,
            quality,
            metadata,
        };

        tasks.insert(id.clone(), task);
        info!("Added download task: {}", id);

        Ok(())
    }

    pub async fn start_task(&self, id: String) -> Result<()> {
        let tasks = self.tasks.lock().await;
        let task = tasks
            .get(&id)
            .cloned()
            .ok_or_else(|| DownloadError::TaskNotFound(id.clone()))?;

        let progress_tx = self.progress_tx.clone();
        let task_id = id.clone();
        
        let downloader = Downloader::new(progress_tx);
        
        let handle = tokio::spawn(async move {
            downloader.download(&task).await
        });

        let mut handles = self.handles.lock().await;
        handles.insert(id, handle);

        info!("Started download task: {}", task_id);
        Ok(())
    }

    pub async fn start_all(&self) -> Result<()> {
        let tasks = self.tasks.lock().await;
        let task_ids: Vec<String> = tasks.keys().cloned().collect();
        
        drop(tasks);

        for id in task_ids {
            if let Err(e) = self.start_task(id.clone()).await {
                error!("Failed to start task {}: {}", id, e);
            }
        }

        Ok(())
    }

    pub async fn cancel_task(&self, id: String) -> Result<()> {
        let mut handles = self.handles.lock().await;
        
        if let Some(handle) = handles.remove(&id) {
            handle.abort();
            info!("Cancelled download task: {}", id);
        } else {
            return Err(DownloadError::TaskNotFound(id));
        }

        Ok(())
    }

    pub async fn cancel_all(&self) -> Result<()> {
        let mut handles = self.handles.lock().await;
        
        for (id, handle) in handles.drain() {
            handle.abort();
            info!("Cancelled download task: {}", id);
        }

        Ok(())
    }

    pub async fn remove_task(&self, id: String) -> Result<()> {
        self.cancel_task(id.clone()).await?;
        
        let mut tasks = self.tasks.lock().await;
        tasks.remove(&id);
        
        info!("Removed download task: {}", id);
        Ok(())
    }

    pub async fn get_progress(&self) -> Result<Vec<DownloadProgress>> {
        let mut rx = self.progress_rx.lock().await;
        let mut progresses = Vec::new();
        
        while let Ok(progress) = rx.try_recv() {
            progresses.push(progress);
        }
        
        Ok(progresses)
    }

    pub async fn get_task_status(&self, id: &str) -> Option<DownloadStatus> {
        let handles = self.handles.lock().await;
        
        if handles.contains_key(id) {
            Some(DownloadStatus::Downloading)
        } else {
            let tasks = self.tasks.lock().await;
            if tasks.contains_key(id) {
                Some(DownloadStatus::Pending)
            } else {
                None
            }
        }
    }

    pub async fn get_all_tasks(&self) -> Vec<DownloadInfo> {
        let tasks = self.tasks.lock().await;
        tasks.values().map(|t| t.metadata.clone()).collect()
    }

    pub fn get_save_directory(&self) -> &PathBuf {
        &self.save_directory
    }
}
