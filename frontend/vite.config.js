import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

// dev 联调：/api 代理到后端 8080（design.md 决策 2，后端因此无需 CORS）
export default defineConfig({
  plugins: [vue()],
  server: {
    proxy: {
      '/api': 'http://localhost:8080',
    },
  },
})
