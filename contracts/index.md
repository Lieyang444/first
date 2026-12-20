# 接口总览

<!-- 生成物，禁止手工编辑：本文件由契约文档集推导而来，手改的内容会在下一次重新生成时消失。 -->
<!-- 重新生成：make contract-doc（唯一写盘路径） -->
<!-- 生成器：backend/src/test/java/com/example/app/contract/ContractIndex.java -->
<!-- 同步守卫：backend/src/test/java/com/example/app/contract/OpenApiIndexTest.java -->

接口事实源是 `contracts/*.openapi.yaml`（版本基线 `3.0.3`）；本表由它生成。「锁值」是该契约文件<b>当前字节</b>的 SHA-256 前 8 位（实测值，不是 `contract.lock` 里的抄件），所以改任一契约的任意一个字节都会翻掉这一列；「实测 ≠ 清单」由 `OpenApiLockManifestTest` 另行判红。

`稳态规格出处` = `openspec/specs/**/*.md` 中逐字写出该端点路径模板（变量名归一后精确相等）的规格文件；多个用 ` + ` 连接。`—` 表示该端点尚未出现在任何稳态规格里——通常是它所属的变更还在途、尚未归档进 `openspec/specs/`，不等于“该行为没有规格约束”。

## 端点总览（50 条 operation）

| 方法 | 端点 | 契约文件 | operationId | 稳态规格出处 | 锁值 |
| --- | --- | --- | --- | --- | --- |
| POST | `/api/admin/attractions` | `attractions.openapi.yaml` | _(未声明)_ | `—` | `718db340` |
| PUT | `/api/admin/attractions/{id}` | `attractions.openapi.yaml` | _(未声明)_ | `—` | `718db340` |
| PUT | `/api/admin/attractions/{id}/posts/{postId}` | `attractions.openapi.yaml` | _(未声明)_ | `—` | `718db340` |
| DELETE | `/api/admin/attractions/{id}/posts/{postId}` | `attractions.openapi.yaml` | _(未声明)_ | `—` | `718db340` |
| GET | `/api/attractions` | `attractions.openapi.yaml` | _(未声明)_ | `—` | `718db340` |
| GET | `/api/attractions/ranking` | `attractions.openapi.yaml` | _(未声明)_ | `—` | `718db340` |
| GET | `/api/attractions/{id}` | `attractions.openapi.yaml` | _(未声明)_ | `—` | `718db340` |
| GET | `/api/attractions/{id}/bookmark` | `attractions.openapi.yaml` | _(未声明)_ | `—` | `718db340` |
| PUT | `/api/attractions/{id}/bookmark` | `attractions.openapi.yaml` | _(未声明)_ | `—` | `718db340` |
| PUT | `/api/attractions/{id}/rating` | `attractions.openapi.yaml` | _(未声明)_ | `—` | `718db340` |
| DELETE | `/api/attractions/{id}/rating` | `attractions.openapi.yaml` | _(未声明)_ | `—` | `718db340` |
| GET | `/api/admin/users/{id}` | `auth.openapi.yaml` | `adminGetUser` | `—` | `202342fd` |
| DELETE | `/api/admin/users/{id}` | `auth.openapi.yaml` | `adminDeleteUser` | `—` | `202342fd` |
| POST | `/api/admin/users/{id}/lock` | `auth.openapi.yaml` | `adminLockUser` | `—` | `202342fd` |
| POST | `/api/admin/users/{id}/unlock` | `auth.openapi.yaml` | `adminUnlockUser` | `—` | `202342fd` |
| POST | `/api/auth/delete` | `auth.openapi.yaml` | `deleteAccount` | `—` | `202342fd` |
| POST | `/api/auth/login` | `auth.openapi.yaml` | `login` | `—` | `202342fd` |
| POST | `/api/auth/logout` | `auth.openapi.yaml` | `logout` | `—` | `202342fd` |
| GET | `/api/auth/me` | `auth.openapi.yaml` | `currentUser` | `—` | `202342fd` |
| POST | `/api/auth/password/change` | `auth.openapi.yaml` | `changePassword` | `—` | `202342fd` |
| POST | `/api/auth/password/reset-confirm` | `auth.openapi.yaml` | `confirmPasswordReset` | `—` | `202342fd` |
| POST | `/api/auth/password/reset-request` | `auth.openapi.yaml` | `requestPasswordReset` | `—` | `202342fd` |
| POST | `/api/auth/refresh` | `auth.openapi.yaml` | `refreshToken` | `—` | `202342fd` |
| POST | `/api/auth/register` | `auth.openapi.yaml` | `register` | `—` | `202342fd` |
| POST | `/api/auth/verify-email` | `auth.openapi.yaml` | `verifyEmail` | `—` | `202342fd` |
| POST | `/api/auth/verify-email/resend` | `auth.openapi.yaml` | `resendVerification` | `—` | `202342fd` |
| GET | `/api/cities` | `city.openapi.yaml` | _(未声明)_ | `—` | `75ec77ad` |
| GET | `/api/cities/{slug}` | `city.openapi.yaml` | _(未声明)_ | `—` | `75ec77ad` |
| GET | `/api/admin/recommend-slots` | `home-ranking.openapi.yaml` | `listRecommendSlots` | `openspec/specs/homepage-data-aggregation/spec.md` | `864af506` |
| POST | `/api/admin/recommend-slots` | `home-ranking.openapi.yaml` | `createRecommendSlot` | `openspec/specs/homepage-data-aggregation/spec.md` | `864af506` |
| PUT | `/api/admin/recommend-slots/{id}` | `home-ranking.openapi.yaml` | `replaceRecommendSlot` | `—` | `864af506` |
| PATCH | `/api/admin/recommend-slots/{id}` | `home-ranking.openapi.yaml` | `patchRecommendSlot` | `—` | `864af506` |
| DELETE | `/api/admin/recommend-slots/{id}` | `home-ranking.openapi.yaml` | `deleteRecommendSlot` | `—` | `864af506` |
| GET | `/api/home/hot-posts` | `home-ranking.openapi.yaml` | `getHotPosts` | `openspec/specs/homepage-data-aggregation/spec.md` | `864af506` |
| GET | `/api/home/top-spots` | `home-ranking.openapi.yaml` | `getTopSpots` | `openspec/specs/homepage-data-aggregation/spec.md` + `openspec/specs/homepage-top-spots/spec.md` + `openspec/specs/typed-response-surface/spec.md` | `864af506` |
| GET | `/api/notifications` | `notification.openapi.yaml` | `listNotifications` | `openspec/specs/user-notifications/spec.md` | `69b64983` |
| PUT | `/api/notifications/read-all` | `notification.openapi.yaml` | `markAllNotificationsRead` | `—` | `69b64983` |
| PUT | `/api/notifications/{id}/read` | `notification.openapi.yaml` | `markNotificationRead` | `—` | `69b64983` |
| GET | `/api/unread-summary` | `notification.openapi.yaml` | `getUnreadSummary` | `openspec/specs/user-notifications/spec.md` | `69b64983` |
| GET | `/api/posts` | `posts.openapi.yaml` | _(未声明)_ | `openspec/specs/posts/spec.md` | `911e6803` |
| POST | `/api/posts` | `posts.openapi.yaml` | _(未声明)_ | `openspec/specs/posts/spec.md` | `911e6803` |
| GET | `/api/posts/{postId}` | `posts.openapi.yaml` | _(未声明)_ | `openspec/specs/posts/spec.md` | `911e6803` |
| PUT | `/api/posts/{postId}` | `posts.openapi.yaml` | _(未声明)_ | `openspec/specs/posts/spec.md` | `911e6803` |
| DELETE | `/api/posts/{postId}` | `posts.openapi.yaml` | _(未声明)_ | `openspec/specs/posts/spec.md` | `911e6803` |
| GET | `/api/interest-tags` | `user-profile.openapi.yaml` | `listInterestTags` | `openspec/specs/user-profile/spec.md` | `663d8fdb` |
| PUT | `/api/me/handle` | `user-profile.openapi.yaml` | `updateMyHandle` | `openspec/specs/user-profile/spec.md` | `663d8fdb` |
| PUT | `/api/me/interests` | `user-profile.openapi.yaml` | `replaceMyInterests` | `openspec/specs/user-profile/spec.md` | `663d8fdb` |
| GET | `/api/me/profile` | `user-profile.openapi.yaml` | `getMyProfile` | `openspec/specs/user-profile/spec.md` | `663d8fdb` |
| PUT | `/api/me/profile` | `user-profile.openapi.yaml` | `updateMyProfile` | `openspec/specs/user-profile/spec.md` | `663d8fdb` |
| GET | `/api/users/{handle}` | `user-profile.openapi.yaml` | `getUserByHandle` | `openspec/specs/user-profile/spec.md` | `663d8fdb` |

改任一契约后跑 make contract-doc 重新生成（唯一写盘路径）：openspec/changes/add-openapi-integration/specs/openapi-contracts/spec.md
