package com.followfun.api.dto;

public final class FileDtos {

    private FileDtos() {
    }

    public record FileUploadResponse(Long fileId, String url, String bucket, String objectKey) {
    }
}
