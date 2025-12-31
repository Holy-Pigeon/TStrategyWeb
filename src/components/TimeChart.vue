<template>
  <div class="time-chart">
    <div v-if="!symbol" class="empty-state">
      <t-icon name="chart-line" size="48px" />
      <p>请搜索并选择股票查看分时图</p>
    </div>
    
    <template v-else>
      <div class="chart-header">
        <div class="stock-info">
          <span class="symbol">{{ symbol }}</span>
          <span class="name">{{ stockName }}</span>
          <span class="price" :class="priceClass">{{ currentPrice }}</span>
          <span class="change" :class="priceClass">{{ changeInfo }}</span>
        </div>
        <div class="meta-info">
          <span>昨收: {{ preClose }}</span>
          <span>今开: {{ openPrice }}</span>
          <span>数据点: {{ tickCount }}</span>
        </div>
      </div>
      
      <div class="chart-container">
        <div ref="chartRef" class="chart"></div>
        <div v-if="loading" class="chart-loading">
          <t-loading />
        </div>
      </div>
    </template>
  </div>
</template>

<script setup>
import { ref, watch, onMounted, onUnmounted, computed, nextTick } from 'vue'
import { getTick } from '../api'

// ECharts 按需引入
import * as echarts from 'echarts/core'
import { LineChart, BarChart } from 'echarts/charts'
import {
  TitleComponent,
  TooltipComponent,
  GridComponent,
  MarkLineComponent
} from 'echarts/components'
import { CanvasRenderer } from 'echarts/renderers'

echarts.use([
  LineChart,
  BarChart,
  TitleComponent,
  TooltipComponent,
  GridComponent,
  MarkLineComponent,
  CanvasRenderer
])

const props = defineProps({
  symbol: String,
  date: String,
})

const chartRef = ref(null)
let chart = null
let refreshTimer = null

const loading = ref(false)
const stockName = ref('')
const preClose = ref('-')
const openPrice = ref('-')
const currentPrice = ref('-')
const changeInfo = ref('-')
const tickCount = ref(0)
const tickData = ref([])

const priceClass = computed(() => {
  const change = tickData.value.length > 0 ? tickData.value[tickData.value.length - 1].change_pct : 0
  return change > 0 ? 'price-up' : change < 0 ? 'price-down' : ''
})

// 生成完整的时间轴 9:15 - 11:30, 13:00 - 15:00
const generateTimeAxis = () => {
  const times = []
  // 上午 9:15 - 11:30
  for (let h = 9; h <= 11; h++) {
    const startMin = h === 9 ? 15 : 0
    const endMin = h === 11 ? 30 : 59
    for (let m = startMin; m <= endMin; m++) {
      times.push(`${h.toString().padStart(2, '0')}:${m.toString().padStart(2, '0')}`)
    }
  }
  // 下午 13:00 - 15:00
  for (let h = 13; h <= 15; h++) {
    const endMin = h === 15 ? 0 : 59
    for (let m = 0; m <= endMin; m++) {
      times.push(`${h.toString().padStart(2, '0')}:${m.toString().padStart(2, '0')}`)
    }
  }
  return times
}

const handleResize = () => {
  chart?.resize()
}

const updateChart = () => {
  if (!chartRef.value) return
  
  // 确保图表已初始化
  if (!chart) {
    chart = echarts.init(chartRef.value)
  }
  
  if (tickData.value.length === 0) return
  
  const fullTimeAxis = generateTimeAxis()
  const preCloseVal = parseFloat(preClose.value) || tickData.value[0]?.price || 0
  
  // 创建时间到数据的映射，按分钟聚合
  const timeDataMap = {}
  let prevVolume = 0
  
  tickData.value.forEach((t, i) => {
    const d = new Date(t.timestamp)
    const timeKey = `${d.getHours().toString().padStart(2, '0')}:${d.getMinutes().toString().padStart(2, '0')}`
    
    // 判断是否在午休时间
    const [h, m] = timeKey.split(':').map(Number)
    const minutes = h * 60 + m
    const isLunchBreak = minutes > 11 * 60 + 30 && minutes < 13 * 60
    
    // 午休时间的数据映射到下午开盘
    let mappedTimeKey = isLunchBreak ? '13:00' : timeKey
    
    // 计算分时成交量（当前累计 - 上一条累计）
    const deltaVolume = i === 0 ? t.volume : Math.max(0, t.volume - prevVolume)
    prevVolume = t.volume
    
    // 如果同一分钟有多条数据，累加成交量，取最新价格
    if (timeDataMap[mappedTimeKey]) {
      timeDataMap[mappedTimeKey].price = t.price
      timeDataMap[mappedTimeKey].volume += deltaVolume
    } else {
      timeDataMap[mappedTimeKey] = {
        price: t.price,
        volume: deltaVolume
      }
    }
  })
  
  // 找到最后一个有数据的时间点索引
  let lastDataIndex = -1
  fullTimeAxis.forEach((time, idx) => {
    if (timeDataMap[time]) {
      lastDataIndex = idx
    }
  })
  
  // 按完整时间轴填充数据，未到达的时间用 null
  const prices = []
  const volumes = []
  let lastPrice = null
  let hasDataStarted = false
  
  fullTimeAxis.forEach((time, idx) => {
    if (timeDataMap[time]) {
      hasDataStarted = true
      lastPrice = timeDataMap[time].price
      prices.push(timeDataMap[time].price)
      volumes.push(timeDataMap[time].volume)
    } else if (hasDataStarted && idx <= lastDataIndex) {
      // 数据开始后、最后数据点之前的空档用上一个价格填充
      prices.push(lastPrice)
      volumes.push(0)
    } else {
      // 数据开始前或最后数据点之后，用 null 不显示
      prices.push(null)
      volumes.push(null)
    }
  })
  
  // 计算价格范围（对称显示）
  const validPrices = prices.filter(p => p !== null)
  if (validPrices.length === 0) return
  
  const minPrice = Math.min(...validPrices)
  const maxPrice = Math.max(...validPrices)
  const maxDiff = Math.max(
    Math.abs(maxPrice - preCloseVal),
    Math.abs(preCloseVal - minPrice),
    preCloseVal * 0.01
  )
  const yMin = preCloseVal - maxDiff * 1.1
  const yMax = preCloseVal + maxDiff * 1.1
  
  // 计算涨跌幅范围
  const pctMax = (yMax - preCloseVal) / preCloseVal * 100
  const pctMin = (yMin - preCloseVal) / preCloseVal * 100

  // 保存数据供 tooltip 使用
  const pricesData = prices
  const volumesData = volumes
  
  const option = {
    animation: false,
    tooltip: {
      trigger: 'axis',
      axisPointer: { type: 'cross' },
      formatter: (params) => {
        const dataIndex = params[0]?.dataIndex
        const time = params[0]?.axisValue
        if (dataIndex == null) return ''
        
        // 直接从数据数组获取
        const price = pricesData[dataIndex]
        const volItem = volumesData[dataIndex]
        const vol = typeof volItem === 'object' ? volItem?.value : volItem
        
        if (price == null && vol == null) return ''
        
        let html = `<div style="font-size:12px"><div><b>${time}</b></div>`
        if (price != null) {
          const change = preCloseVal > 0 ? ((price - preCloseVal) / preCloseVal * 100).toFixed(2) : '0.00'
          html += `<div>价格: ${price.toFixed(2)}</div>`
          html += `<div>涨跌: <span style="color:${change > 0 ? '#e53935' : '#43a047'}">${change > 0 ? '+' : ''}${change}%</span></div>`
        }
        if (vol != null) {
          html += `<div>成交: ${(vol / 100).toFixed(0)}手</div>`
        }
        html += '</div>'
        return html
      },
    },
    axisPointer: {
      link: [{ xAxisIndex: 'all' }]
    },
    grid: [
      { left: 60, right: 60, top: 20, bottom: '30%' },
      { left: 60, right: 60, top: '78%', bottom: 30 },
    ],
    xAxis: [
      {
        type: 'category',
        data: fullTimeAxis,
        boundaryGap: false,
        axisLine: { lineStyle: { color: '#ddd' } },
        axisTick: { show: false },
        axisLabel: { 
          fontSize: 10,
          formatter: (value) => {
            // 只显示关键时间点，11:30/13:00 合并显示避免重叠
            const showTimes = ['09:30', '10:00', '10:30', '11:00', '14:00', '14:30', '15:00']
            if (showTimes.includes(value)) return value
            if (value === '11:30') return '11:30/13:00'
            return ''
          }
        },
        splitLine: { show: true, lineStyle: { type: 'dashed', color: '#eee' } },
        gridIndex: 0,
      },
      {
        type: 'category',
        data: fullTimeAxis,
        boundaryGap: false,
        axisLine: { lineStyle: { color: '#ddd' } },
        axisTick: { show: false },
        axisLabel: { show: false },
        gridIndex: 1,
      },
    ],
    yAxis: [
      {
        type: 'value',
        min: yMin,
        max: yMax,
        splitNumber: 4,
        axisLabel: { 
          fontSize: 10,
          formatter: (val) => val.toFixed(2)
        },
        splitLine: { lineStyle: { type: 'dashed', color: '#eee' } },
        gridIndex: 0,
        position: 'left',
      },
      {
        type: 'value',
        min: pctMin,
        max: pctMax,
        splitNumber: 4,
        axisLabel: { 
          fontSize: 10,
          formatter: (val) => `${val > 0 ? '+' : ''}${val.toFixed(2)}%`
        },
        splitLine: { show: false },
        gridIndex: 0,
        position: 'right',
      },
      {
        type: 'value',
        splitNumber: 2,
        axisLabel: { 
          fontSize: 10,
          formatter: (val) => {
            if (val === null || val === undefined) return ''
            return val >= 10000 ? (val / 10000).toFixed(0) + '万' : (val / 100).toFixed(0)
          },
        },
        splitLine: { lineStyle: { type: 'dashed', color: '#eee' } },
        gridIndex: 1,
      },
    ],
    series: [
      {
        name: '价格',
        type: 'line',
        data: prices,
        symbol: 'none',
        connectNulls: false,
        lineStyle: { width: 1, color: '#1890ff' },
        areaStyle: {
          color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
            { offset: 0, color: 'rgba(24,144,255,0.2)' },
            { offset: 1, color: 'rgba(24,144,255,0.02)' },
          ]),
        },
        markLine: {
          silent: true,
          symbol: 'none',
          lineStyle: { color: '#faad14', type: 'dashed', width: 1 },
          data: [{ yAxis: preCloseVal }],
          label: { show: false },
        },
        xAxisIndex: 0,
        yAxisIndex: 0,
      },
      {
        name: '成交量',
        type: 'bar',
        data: volumes.map((v, idx) => {
          if (v === null) return null
          const price = prices[idx]
          let color = '#1890ff'
          if (price !== null) {
            if (idx === 0 || prices[idx - 1] === null) {
              color = price >= preCloseVal ? '#e53935' : '#43a047'
            } else {
              color = price >= prices[idx - 1] ? '#e53935' : '#43a047'
            }
          }
          return {
            value: v,
            itemStyle: { color }
          }
        }),
        xAxisIndex: 1,
        yAxisIndex: 2,
      },
    ],
  }
  
  chart.setOption(option, true)
  chart.resize()
}

// 更新头部信息
const updateHeaderInfo = () => {
  if (tickData.value.length > 0) {
    const last = tickData.value[tickData.value.length - 1]
    currentPrice.value = last.price?.toFixed(2) || '-'
    const change = last.change_pct || 0
    const sign = change > 0 ? '+' : ''
    changeInfo.value = `${sign}${change.toFixed(2)}%`
    tickCount.value = tickData.value.length
  }
}

const fetchData = async (silent = false) => {
  if (!props.symbol || !props.date) return
  
  if (!silent) {
    loading.value = true
  }
  try {
    const res = await getTick(props.symbol, props.date)
    const data = res.data
    
    stockName.value = data.name || ''
    preClose.value = data.pre_close?.toFixed(2) || '-'
    openPrice.value = data.open?.toFixed(2) || '-'
    tickData.value = data.ticks || []
    
    // 更新头部信息
    updateHeaderInfo()
    
    // 等待 DOM 更新后再渲染图表
    await nextTick()
    updateChart()
  } catch (err) {
    console.error('获取 tick 数据失败:', err)
    tickData.value = []
  } finally {
    loading.value = false
  }
}

// 启动自动刷新
const startAutoRefresh = () => {
  stopAutoRefresh()
  refreshTimer = setInterval(() => {
    fetchData(true) // silent 模式，不显示 loading
  }, 3000)
}

const stopAutoRefresh = () => {
  if (refreshTimer) {
    clearInterval(refreshTimer)
    refreshTimer = null
  }
}

watch(() => [props.symbol, props.date], () => {
  stopAutoRefresh()
  if (props.symbol && props.date) {
    fetchData()
    startAutoRefresh()
  }
}, { immediate: true })

onMounted(() => {
  window.addEventListener('resize', handleResize)
})

onUnmounted(() => {
  window.removeEventListener('resize', handleResize)
  stopAutoRefresh()
  chart?.dispose()
})
</script>

<style scoped>
.time-chart {
  height: 100%;
  display: flex;
  flex-direction: column;
}

.empty-state {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  color: var(--td-text-color-placeholder);
}

.empty-state p {
  margin-top: 16px;
}

.chart-header {
  padding: 16px 20px;
  border-bottom: 1px solid var(--td-component-stroke);
}

.stock-info {
  display: flex;
  align-items: baseline;
  gap: 12px;
  margin-bottom: 8px;
}

.symbol {
  font-size: 20px;
  font-weight: 600;
}

.name {
  font-size: 14px;
  color: var(--td-text-color-secondary);
}

.price {
  font-size: 28px;
  font-weight: 600;
  margin-left: auto;
}

.change {
  font-size: 18px;
  font-weight: 500;
}

.meta-info {
  display: flex;
  gap: 24px;
  font-size: 13px;
  color: var(--td-text-color-secondary);
}

.chart-container {
  flex: 1;
  position: relative;
  min-height: 450px;
}

.chart {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
}

.chart-loading {
  position: absolute;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
}

.price-up {
  color: #e53935;
}

.price-down {
  color: #43a047;
}
</style>
