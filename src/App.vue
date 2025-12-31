<template>
  <div class="app">
    <header class="app-header">
      <h1>TStrategy 分时数据查看器</h1>
      <div class="header-actions">
        <t-date-picker
          v-model="selectedDate"
          :disable-date="disableDate"
          placeholder="选择日期"
          style="width: 160px"
        />
        <t-tag v-if="summary" theme="primary" variant="light">
          {{ summary.symbol_count }} 只股票
        </t-tag>
      </div>
    </header>

    <main class="app-main">
      <aside class="sidebar">
        <StockList
          :date="selectedDate"
          :selected-symbol="selectedSymbol"
          @select="handleSelectStock"
        />
      </aside>
      <section class="content">
        <TimeChart
          :symbol="selectedSymbol"
          :date="selectedDate"
        />
      </section>
    </main>
  </div>
</template>

<script setup>
import { ref, onMounted, watch } from 'vue'
import { getDates, getSummary } from './api'
import StockList from './components/StockList.vue'
import TimeChart from './components/TimeChart.vue'

const selectedDate = ref('')
const selectedSymbol = ref('')
const availableDates = ref([])
const summary = ref(null)

const disableDate = (date) => {
  if (availableDates.value.length === 0) return false
  const dateStr = date.toISOString().split('T')[0]
  return !availableDates.value.includes(dateStr)
}

const fetchDates = async () => {
  try {
    const res = await getDates()
    availableDates.value = res.data.dates || []
    if (availableDates.value.length > 0 && !selectedDate.value) {
      selectedDate.value = availableDates.value[availableDates.value.length - 1]
    }
  } catch (err) {
    console.error('获取日期列表失败:', err)
  }
}

const fetchSummary = async () => {
  if (!selectedDate.value) return
  try {
    const res = await getSummary(selectedDate.value)
    summary.value = res.data
  } catch (err) {
    console.error('获取概要失败:', err)
  }
}

const handleSelectStock = (stock) => {
  selectedSymbol.value = stock.symbol
}

watch(selectedDate, () => {
  selectedSymbol.value = ''
  fetchSummary()
})

onMounted(() => {
  fetchDates()
})
</script>

<style>
* {
  margin: 0;
  padding: 0;
  box-sizing: border-box;
}

html, body, #app {
  height: 100%;
}

body {
  font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif;
}
</style>

<style scoped>
.app {
  height: 100%;
  display: flex;
  flex-direction: column;
  background: var(--td-bg-color-page);
}

.app-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 24px;
  height: 56px;
  background: #fff;
  border-bottom: 1px solid var(--td-component-stroke);
}

.app-header h1 {
  font-size: 18px;
  font-weight: 600;
}

.header-actions {
  display: flex;
  align-items: center;
  gap: 16px;
}

.app-main {
  flex: 1;
  display: flex;
  overflow: hidden;
}

.sidebar {
  width: 280px;
  background: #fff;
  border-right: 1px solid var(--td-component-stroke);
  display: flex;
  flex-direction: column;
}

.content {
  flex: 1;
  background: #fff;
  margin: 12px;
  border-radius: 6px;
  box-shadow: 0 1px 3px rgba(0, 0, 0, 0.05);
}
</style>
