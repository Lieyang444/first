/** 调用后端示例接口，返回 message 文本；任何失败（HTTP 错误或网络不可达）都抛出异常。 */
export async function fetchHello() {
  const res = await fetch('/api/hello')
  if (!res.ok) {
    throw new Error(`/api/hello failed with status ${res.status}`)
  }
  const data = await res.json()
  return data.message
}
