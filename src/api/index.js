import axios from 'axios'

const api = axios.create({
  baseURL: '/api',
  timeout: 30000,
})

// 获取有数据的日期列表
export const getDates = () => api.get('/meta/dates')

// 获取股票列表
export const getSymbols = (params) => api.get('/symbols', { params })

// 搜索股票
export const searchSymbols = (q, limit = 20) => 
  api.get('/symbols/search', { params: { q, limit } })

// 获取单只股票 tick 数据
export const getTick = (symbol, date) => api.get(`/tick/${symbol}/${date}`)

// 获取股票元数据
export const getMeta = (symbol, date) => api.get(`/meta/${symbol}/${date}`)

// 获取日期概要
export const getSummary = (date) => api.get(`/meta/summary/${date}`)

export default api
