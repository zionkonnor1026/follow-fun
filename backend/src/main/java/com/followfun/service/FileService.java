package com.followfun.service;

import com.followfun.api.dto.FileDtos.FileUploadResponse;
import com.followfun.common.BizException;
import com.followfun.common.ErrorCode;
import com.followfun.config.AppProperties;
import com.followfun.domain.entity.FileObjectEntity;
import com.followfun.domain.enums.FileAccessPolicy;
import com.followfun.domain.enums.FileStatus;
import com.followfun.repository.FileObjectRepository;
import io.minio.BucketExistsArgs;
import io.minio.GetPresignedObjectUrlArgs;
import io.minio.MakeBucketArgs;
import io.minio.MinioClient;
import io.minio.PutObjectArgs;
import io.minio.http.Method;
import java.io.InputStream;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import org.springframework.web.multipart.MultipartFile;

@Service
public class FileService {

    private static final Set<String> ALLOWED_IMAGE_TYPES = Set.of("image/jpeg", "image/png", "image/webp");

    private final AppProperties appProperties;
    private final MinioClient minioClient;
    private final FileObjectRepository fileObjectRepository;

    public FileService(AppProperties appProperties, MinioClient minioClient, FileObjectRepository fileObjectRepository) {
        this.appProperties = appProperties;
        this.minioClient = minioClient;
        this.fileObjectRepository = fileObjectRepository;
    }

    @Transactional
    public FileUploadResponse uploadImage(
            MultipartFile file,
            String bizType,
            String bizId,
            Long uploaderId,
            FileAccessPolicy accessPolicy
    ) {
        if (file == null || file.isEmpty()) {
            throw new BizException(ErrorCode.BAD_REQUEST, "文件不能为空");
        }
        String contentType = file.getContentType();
        if (!ALLOWED_IMAGE_TYPES.contains(contentType)) {
            throw new BizException(ErrorCode.BAD_REQUEST, "仅支持jpg、png、webp图片");
        }
        String bucket = accessPolicy == FileAccessPolicy.PUBLIC
                ? appProperties.storage().publicBucket()
                : appProperties.storage().privateBucket();
        String objectKey = buildObjectKey(bizType, file.getOriginalFilename());
        try {
            ensureBucket(bucket);
            try (InputStream inputStream = file.getInputStream()) {
                minioClient.putObject(PutObjectArgs.builder()
                        .bucket(bucket)
                        .object(objectKey)
                        .contentType(contentType)
                        .stream(inputStream, file.getSize(), -1)
                        .build());
            }
        } catch (Exception exception) {
            throw new BizException(ErrorCode.SYSTEM_ERROR, "文件上传失败");
        }

        FileObjectEntity fileObject = new FileObjectEntity();
        fileObject.setBucket(bucket);
        fileObject.setObjectKey(objectKey);
        fileObject.setOriginalName(file.getOriginalFilename());
        fileObject.setContentType(contentType);
        fileObject.setFileSize(file.getSize());
        fileObject.setBizType(bizType);
        fileObject.setBizId(bizId);
        fileObject.setUploaderId(uploaderId);
        fileObject.setAccessPolicy(accessPolicy);
        fileObject.setStatus(FileStatus.ACTIVE);
        fileObjectRepository.save(fileObject);
        return new FileUploadResponse(fileObject.getId(), buildUrl(bucket, objectKey, accessPolicy), bucket, objectKey);
    }

    public String buildUrl(String bucket, String objectKey, FileAccessPolicy accessPolicy) {
        if (accessPolicy == FileAccessPolicy.PUBLIC) {
            return appProperties.storage().endpoint() + "/" + bucket + "/" + objectKey;
        }
        try {
            return minioClient.getPresignedObjectUrl(GetPresignedObjectUrlArgs.builder()
                    .method(Method.GET)
                    .bucket(bucket)
                    .object(objectKey)
                    .expiry((int) appProperties.storage().presignedUrlExpireMinutes(), TimeUnit.MINUTES)
                    .build());
        } catch (Exception exception) {
            throw new BizException(ErrorCode.SYSTEM_ERROR, "文件访问链接生成失败");
        }
    }

    private void ensureBucket(String bucket) throws Exception {
        boolean exists = minioClient.bucketExists(BucketExistsArgs.builder().bucket(bucket).build());
        if (!exists) {
            minioClient.makeBucket(MakeBucketArgs.builder().bucket(bucket).build());
        }
    }

    private String buildObjectKey(String bizType, String originalName) {
        String extension = "";
        if (StringUtils.hasText(originalName) && originalName.lastIndexOf('.') >= 0) {
            extension = originalName.substring(originalName.lastIndexOf('.')).toLowerCase();
        }
        String prefix = StringUtils.hasText(bizType) ? bizType.toLowerCase() : "common";
        return prefix + "/" + UUID.randomUUID() + extension;
    }
}
