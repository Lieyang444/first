package com.example.app.task;

import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/**
 * task 包内的错误映射。用 basePackages 限定作用域，避免这个业务模块顺手改掉
 * {@code demo-api} 等其他接口的错误响应形状（design.md D-3）。
 * 400 一律是 {errors:{字段:中文文案}}；404 一律是 {error, taskId} 两个字段。
 */
@RestControllerAdvice(basePackages = "com.example.app.task")
public class TaskApiAdvice {

    @ExceptionHandler(TaskFieldException.class)
    public ResponseEntity<Map<String, Object>> onFieldError(TaskFieldException error) {
        return ResponseEntity.badRequest()
                .body(Map.of("errors", Map.of(error.field(), error.message())));
    }

    /**
     * 「任务不存在」→ 404，响应体恰好两个字段：error 供人读，taskId 供前端定位失败行。
     * 不用 403（等于宣布资源存在），也不用框架默认的 timestamp/status/path 错误体。
     */
    @ExceptionHandler(TaskNotFoundException.class)
    public ResponseEntity<Map<String, Object>> onNotFound(TaskNotFoundException error) {
        return ResponseEntity.status(HttpStatus.NOT_FOUND)
                .body(Map.of("error", error.getMessage(), "taskId", error.taskId()));
    }

    /** 请求体连 JSON 都解析不了时，也用同一套错误形状，字段名归到 body。 */
    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ResponseEntity<Map<String, Object>> onUnreadableBody(HttpMessageNotReadableException error) {
        return ResponseEntity.badRequest()
                .body(Map.of("errors", Map.of("body", "请求体不是可解析的 JSON 对象")));
    }
}
