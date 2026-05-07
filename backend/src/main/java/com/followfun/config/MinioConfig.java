package com.followfun.config;

import io.minio.MinioClient;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class MinioConfig {

    @Bean
    public MinioClient minioClient(AppProperties appProperties) {
        return MinioClient.builder()
                .endpoint(appProperties.storage().endpoint())
                .credentials(appProperties.storage().accessKey(), appProperties.storage().secretKey())
                .build();
    }
}
