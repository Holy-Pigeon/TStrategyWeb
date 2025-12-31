import { createApp } from 'vue'
import App from './App.vue'

// TDesign 按需引入
import { 
  Input, 
  Loading, 
  Icon,
  Pagination,
  MessagePlugin
} from 'tdesign-vue-next'
import 'tdesign-vue-next/es/style/index.css'

const app = createApp(App)

// 注册需要的组件
app.use(Input)
app.use(Loading)
app.use(Icon)
app.use(Pagination)

app.mount('#app')
