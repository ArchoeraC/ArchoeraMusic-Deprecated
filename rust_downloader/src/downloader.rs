use crate::error::{DownloadError, Result};
use crate::models::{DownloadInfo, DownloadProgress, DownloadStatus, Quality};
use futures::StreamExt;
use log::{debug, info};
use reqwest::Client;
use std::path::PathBuf;
use tokio::fs::File;
use tokio::io::AsyncWriteExt;
use tokio::sync::mpsc;

#[derive(Debug, Clone)]
pub struct DownloadTask {
    pub id: String,
    pub url: String,
    pub save_path: PathBuf,
    pub quality: Quality,
    pub metadata: DownloadInfo,
}

pub struct Downloader {
    client: Client,
    progress_tx: mpsc::Sender<DownloadProgress>,
}

impl Downloader {
    pub fn new(progress_tx: mpsc::Sender<DownloadProgress>) -> Self {
        Self {
            client: Client::builder()
                .timeout(std::time::Duration::from_secs(30))
                .build()
                .expect("Failed to create HTTP client"),
            progress_tx,
        }
    }

    pub async fn download(&self, task: &DownloadTask) -> Result<()> {
        info!("Starting download: {} -> {:?}", task.id, task.save_path);

        self.send_progress(DownloadProgress {
            id: task.id.clone(),
            status: DownloadStatus::Downloading,
            downloaded: 0,
            total: None,
            speed: 0.0,
        })
        .await?;

        let response = self
            .client
            .get(&task.url)
            .send()
            .await
            .map_err(|e| DownloadError::NetworkError(e.to_string()))?;

        if !response.status().is_success() {
            return Err(DownloadError::HttpError(response.status().as_u16()));
        }

        let total_size = response.content_length();

        self.send_progress(DownloadProgress {
            id: task.id.clone(),
            status: DownloadStatus::Downloading,
            downloaded: 0,
            total: total_size,
            speed: 0.0,
        })
        .await?;

        let mut stream = response.bytes_stream();
        let mut file = File::create(&task.save_path)
            .await
            .map_err(|e| DownloadError::IoError(e.to_string()))?;

        let mut downloaded: u64 = 0;
        let mut last_update = std::time::Instant::now();
        let mut last_downloaded: u64 = 0;

        while let Some(chunk) = stream.next().await {
            let chunk = chunk.map_err(|e| DownloadError::IoError(e.to_string()))?;
            
            file.write_all(&chunk)
                .await
                .map_err(|e| DownloadError::IoError(e.to_string()))?;

            downloaded += chunk.len() as u64;

            let now = std::time::Instant::now();
            let elapsed = now.duration_since(last_update).as_secs_f64();

            if elapsed >= 0.5 {
                let speed = (downloaded - last_downloaded) as f64 / elapsed;
                
                self.send_progress(DownloadProgress {
                    id: task.id.clone(),
                    status: DownloadStatus::Downloading,
                    downloaded,
                    total: total_size,
                    speed,
                })
                .await?;

                last_update = now;
                last_downloaded = downloaded;

                debug!(
                    "Download {} progress: {}/{} ({:.2}%)",
                    task.id,
                    downloaded,
                    total_size.unwrap_or(0),
                    if let Some(total) = total_size {
                        (downloaded as f64 / total as f64) * 100.0
                    } else {
                        0.0
                    }
                );
            }
        }

        file.flush()
            .await
            .map_err(|e| DownloadError::IoError(e.to_string()))?;

        self.send_progress(DownloadProgress {
            id: task.id.clone(),
            status: DownloadStatus::Completed,
            downloaded,
            total: total_size,
            speed: 0.0,
        })
        .await?;

        info!("Download completed: {} -> {:?}", task.id, task.save_path);
        Ok(())
    }

    async fn send_progress(&self, progress: DownloadProgress) -> Result<()> {
        self.progress_tx
            .send(progress)
            .await
            .map_err(|e| DownloadError::ChannelError(e.to_string()))
    }
}
