package com.followfun.service;

import com.followfun.chat.document.MongoSequenceDocument;
import org.springframework.data.mongodb.core.FindAndModifyOptions;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.query.Criteria;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.data.mongodb.core.query.Update;
import org.springframework.stereotype.Service;

@Service
public class MongoSequenceService {

    private final MongoTemplate mongoTemplate;

    public MongoSequenceService(MongoTemplate mongoTemplate) {
        this.mongoTemplate = mongoTemplate;
    }

    public long next(String name) {
        Query query = Query.query(Criteria.where("_id").is(name));
        Update update = new Update().inc("value", 1);
        MongoSequenceDocument sequence = mongoTemplate.findAndModify(
                query,
                update,
                FindAndModifyOptions.options().returnNew(true).upsert(true),
                MongoSequenceDocument.class
        );
        return sequence == null ? 1L : sequence.getValue();
    }
}
