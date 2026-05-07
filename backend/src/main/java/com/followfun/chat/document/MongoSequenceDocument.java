package com.followfun.chat.document;

import lombok.Getter;
import lombok.Setter;
import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;

@Getter
@Setter
@Document("mongo_sequence")
public class MongoSequenceDocument {

    @Id
    private String id;

    private long value;
}
