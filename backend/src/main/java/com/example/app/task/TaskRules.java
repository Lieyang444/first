package com.example.app.task;

import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeFormatterBuilder;
import java.time.format.DateTimeParseException;
import java.time.format.ResolverStyle;
import java.time.temporal.ChronoField;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * 任务字段的领域规则，change: add-task-management。
 * 校验集中在这一处，创建与更新共用同一套规则；失败一律抛 {@link TaskFieldException}，
 * 由 {@link TaskApiAdvice} 统一转成 400 的 {@code {errors:{字段:文案}}}。
 * 不引入 spring-boot-starter-validation：规则只有四条，手写换来文案可控且零新增依赖（design.md D-2）。
 */
public final class TaskRules {

    public static final int TITLE_MIN_LENGTH = 10;
    public static final int TITLE_MAX_LENGTH = 200;
    public static final int TAG_MAX_COUNT = 10;
    public static final int TAG_MAX_LENGTH = 20;

    /** 严格模式：月份必须是 01-12、日期必须是该月真实存在的天，且必须补零成 4-2-2 位。 */
    private static final DateTimeFormatter DUE_DATE_FORMAT = new DateTimeFormatterBuilder()
            .appendValue(ChronoField.YEAR, 4, 4, java.time.format.SignStyle.EXCEEDS_PAD)
            .appendLiteral('-')
            .appendValue(ChronoField.MONTH_OF_YEAR, 2, 2, java.time.format.SignStyle.NOT_NEGATIVE)
            .appendLiteral('-')
            .appendValue(ChronoField.DAY_OF_MONTH, 2, 2, java.time.format.SignStyle.NOT_NEGATIVE)
            .toFormatter()
            .withResolverStyle(ResolverStyle.STRICT);

    private TaskRules() {
    }

    /** 标题：去首尾空白后长度须在 10 到 200 之间，返回去空白后的值。 */
    public static String title(String raw) {
        String trimmed = raw == null ? "" : raw.trim();
        if (trimmed.isEmpty()) {
            throw new TaskFieldException("title", "任务标题不能为空");
        }
        if (trimmed.length() < TITLE_MIN_LENGTH) {
            throw new TaskFieldException("title", "任务标题至少 " + TITLE_MIN_LENGTH
                    + " 个字符，当前 " + trimmed.length() + " 个");
        }
        if (trimmed.length() > TITLE_MAX_LENGTH) {
            throw new TaskFieldException("title", "任务标题最多 " + TITLE_MAX_LENGTH
                    + " 个字符，当前 " + trimmed.length() + " 个");
        }
        return trimmed;
    }

    /** 优先级：只接受 LOW/MEDIUM/HIGH 三个大写名，其余（含小写与未知值）一律拒绝。 */
    public static TaskPriority priority(String raw) {
        if (raw != null) {
            for (TaskPriority candidate : TaskPriority.values()) {
                if (candidate.name().equals(raw)) {
                    return candidate;
                }
            }
        }
        throw new TaskFieldException("priority", "任务优先级必须是 LOW、MEDIUM 或 HIGH");
    }

    /** 截止日期：严格解析自然日，不做"必须晚于今天"的校验，也不做时区换算。 */
    public static LocalDate dueDate(String raw) {
        if (raw != null) {
            try {
                return LocalDate.parse(raw, DUE_DATE_FORMAT);
            } catch (DateTimeParseException invalid) {
                throw new TaskFieldException("dueDate", "截止日期格式不合法，应为 YYYY-MM-DD（如 2026-12-31）");
            }
        }
        throw new TaskFieldException("dueDate", "截止日期格式不合法，应为 YYYY-MM-DD（如 2026-12-31）");
    }

    /** 标签：逐项去空白 → 丢弃空白项 → 按首次出现顺序去重；单个不超过 20 字，最多 10 个。 */
    public static List<String> tags(List<String> raw) {
        if (raw == null || raw.isEmpty()) {
            return List.of();
        }
        if (raw.size() > TAG_MAX_COUNT) {
            throw new TaskFieldException("tags",
                    "标签最多 " + TAG_MAX_COUNT + " 个，当前 " + raw.size() + " 个");
        }
        Set<String> unique = new LinkedHashSet<>();
        for (String tag : raw) {
            if (tag == null) {
                continue;
            }
            String trimmed = tag.trim();
            if (trimmed.isEmpty()) {
                continue;
            }
            if (trimmed.length() > TAG_MAX_LENGTH) {
                throw new TaskFieldException("tags", "单个标签最多 " + TAG_MAX_LENGTH
                        + " 个字符，当前 " + trimmed.length() + " 个");
            }
            unique.add(trimmed);
        }
        return List.copyOf(unique);
    }
}
