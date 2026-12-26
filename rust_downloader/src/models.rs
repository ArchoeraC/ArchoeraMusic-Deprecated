use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub enum Quality {
    Standard,
    High,
    Lossless,
    HiRes,
}

impl Default for Quality {
    fn default() -> Self {
        Quality::High
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub enum DownloadStatus {
    Pending,
    Downloading,
    Paused,
    Completed,
    Failed,
    Cancelled,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DownloadInfo {
    pub id: String,
    pub title: String,
    pub artist: String,
    pub album: Option<String>,
    pub duration: Option<u64>,
    pub cover_url: Option<String>,
    pub quality: Quality,
    pub file_size: Option<u64>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DownloadProgress {
    pub id: String,
    pub status: DownloadStatus,
    pub downloaded: u64,
    pub total: Option<u64>,
    pub speed: f64,
}

impl DownloadProgress {
    pub fn percentage(&self) -> f64 {
        if let Some(total) = self.total {
            if total > 0 {
                return (self.downloaded as f64 / total as f64) * 100.0;
            }
        }
        0.0
    }

    pub fn is_complete(&self) -> bool {
        matches!(self.status, DownloadStatus::Completed)
    }
}
