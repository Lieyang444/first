<script setup>
import { onMounted, ref } from 'vue'
import { fetchHello } from './api.js'

const status = ref('loading')
const message = ref('')

onMounted(async () => {
  try {
    message.value = await fetchHello()
    status.value = 'ok'
  } catch (err) {
    status.value = 'error'
    message.value = String(err)
  }
})
</script>

<template>
  <main>
    <h1>my-first-project</h1>
    <p v-if="status === 'loading'">正在连接后端……</p>
    <p v-else-if="status === 'ok'" id="hello-message">{{ message }}</p>
    <p v-else id="hello-error">后端不可用：{{ message }}</p>
  </main>
</template>
