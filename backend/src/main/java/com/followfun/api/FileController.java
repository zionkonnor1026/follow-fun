package com.followfun.api;

import com.followfun.api.dto.FileDtos.FileUploadResponse;
import com.followfun.common.ApiResponse;
import com.followfun.domain.enums.FileAccessPolicy;
import com.followfun.service.FileService;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/files")
public class FileController {

    private final FileService fileService;

    public FileController(FileService fileService) {
        this.fileService = fileService;
    }

    @PostMapping("/images")
    public ApiResponse<FileUploadResponse> uploadImage(
            @RequestParam MultipartFile file,
            @RequestParam(defaultValue = "COMMON") String bizType,
            @RequestParam(required = false) String bizId,
            @RequestParam(required = false) Long uploaderId,
            @RequestParam(defaultValue = "PRIVATE") FileAccessPolicy accessPolicy
    ) {
        return ApiResponse.ok(fileService.uploadImage(file, bizType, bizId, uploaderId, accessPolicy));
    }
}
