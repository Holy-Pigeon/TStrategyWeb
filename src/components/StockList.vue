<template>
  <div class="stock-list">
    <div class="search-box">
      <t-input
        v-model="keyword"
        placeholder="输入股票代码或名称搜索"
        clearable
        @enter="handleSearch"
        @clear="handleClear"
      >
        <template #prefix-icon>
          <search-icon />
        </template>
      </t-input>
    </div>

    <div class="list-container">
      <div v-if="!keyword && !stocks.length" class="empty-tip">
        请输入股票代码或名称进行搜索
      </div>
      <div v-else-if="loading" class="loading-tip">
        <t-loading size="small" /> 搜索中...
      </div>
      <div v-else-if="keyword && !stocks.length" class="empty-tip">
        未找到匹配的股票
      </div>
      <div v-else class="stock-items">
        <div
          v-for="stock in stocks"
          :key="stock.symbol"
          class="stock-item"
          :class="{ active: stock.symbol === selectedSymbol }"
          @click="handleSelect(stock)"
        >
          <span class="symbol">{{ stock.symbol }}</span>
          <span class="name">{{ stock.name }}</span>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, watch } from 'vue'
import { SearchIcon } from 'tdesign-icons-vue-next'
import { searchSymbols } from '../api'

const props = defineProps({
  date: String,
  selectedSymbol: String,
})

const emit = defineEmits(['select'])

const keyword = ref('')
const stocks = ref([])
const loading = ref(false)

let searchTimer = null

const handleSearch = async () => {
  if (!keyword.value || keyword.value.length < 1) {
    stocks.value = []
    return
  }
  
  loading.value = true
  try {
    const res = await searchSymbols(keyword.value, 50)
    stocks.value = res.data || []
  } catch (err) {
    console.error('搜索失败:', err)
    stocks.value = []
  } finally {
    loading.value = false
  }
}

const handleClear = () => {
  stocks.value = []
}

const handleSelect = (stock) => {
  emit('select', stock)
}

// 输入时自动搜索（防抖）
watch(keyword, (val) => {
  clearTimeout(searchTimer)
  if (!val) {
    stocks.value = []
    return
  }
  searchTimer = setTimeout(handleSearch, 300)
})
</script>

<style scoped>
.stock-list {
  display: flex;
  flex-direction: column;
  height: 100%;
}

.search-box {
  padding: 12px;
  border-bottom: 1px solid var(--td-component-stroke);
}

.list-container {
  flex: 1;
  overflow: auto;
}

.empty-tip, .loading-tip {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  height: 120px;
  color: var(--td-text-color-placeholder);
  font-size: 14px;
}

.stock-items {
  padding: 4px 0;
}

.stock-item {
  display: flex;
  align-items: center;
  padding: 10px 16px;
  cursor: pointer;
  transition: background 0.2s;
}

.stock-item:hover {
  background: var(--td-bg-color-container-hover);
}

.stock-item.active {
  background: var(--td-brand-color-light);
}

.stock-item .symbol {
  width: 70px;
  font-size: 14px;
  font-weight: 500;
  color: var(--td-text-color-primary);
}

.stock-item .name {
  flex: 1;
  font-size: 13px;
  color: var(--td-text-color-secondary);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
</style>
