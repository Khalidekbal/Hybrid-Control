#pragma once
#include <stdint.h>
#include <stdbool.h>
#define IRAM_ATTR
typedef int gpio_num_t; typedef int portMUX_TYPE; typedef void* TaskHandle_t; typedef void* esp_timer_handle_t;
#define portMUX_INITIALIZER_UNLOCKED 0
#define portENTER_CRITICAL(x) (void)(x)
#define portEXIT_CRITICAL(x) (void)(x)
#define portENTER_CRITICAL_ISR(x) (void)(x)
#define portEXIT_CRITICAL_ISR(x) (void)(x)
enum{GPIO_NUM_5=5,GPIO_NUM_19=19,GPIO_NUM_21=21,GPIO_NUM_23=23,GPIO_NUM_25=25,GPIO_NUM_26=26,GPIO_NUM_32=32,GPIO_NUM_33=33};
enum{LEDC_TIMER_0,LEDC_LOW_SPEED_MODE=0,LEDC_CHANNEL_0=0,LEDC_TIMER_8_BIT=8,LEDC_AUTO_CLK=0,LEDC_INTR_DISABLE=0};
enum{UART_NUM_0,UART_DATA_8_BITS=0,UART_PARITY_DISABLE=0,UART_STOP_BITS_1=0,UART_HW_FLOWCTRL_DISABLE=0,UART_SCLK_DEFAULT=0};
enum{GPIO_MODE_OUTPUT,GPIO_MODE_INPUT,GPIO_PULLUP_DISABLE=0,GPIO_PULLUP_ENABLE=1,GPIO_PULLDOWN_DISABLE=0,GPIO_INTR_DISABLE=0,GPIO_INTR_ANYEDGE=1};
typedef struct{int baud_rate,data_bits,parity,stop_bits,flow_ctrl,source_clk;}uart_config_t;
typedef struct{int speed_mode,duty_resolution,timer_num,freq_hz,clk_cfg;}ledc_timer_config_t;
typedef struct{int gpio_num,speed_mode,channel,intr_type,timer_sel,duty,hpoint;}ledc_channel_config_t;
typedef struct{uint64_t pin_bit_mask;int mode,pull_up_en,pull_down_en,intr_type;}gpio_config_t;
typedef struct{void(*callback)(void*);const char*name;}esp_timer_create_args_t;
#define pdTRUE 1
#define portMAX_DELAY 0
static int g_pin[64]; static uint32_t g_duty; static int64_t g_us;
static void plant_tick(void); static int sim_cmd(uint8_t*);
#define gpio_get_level(p) (g_pin[p])
#define gpio_set_level(p,v) (g_pin[p]=(v))
#define ledc_set_duty(m,c,d) (g_duty=(d))
#define ledc_update_duty(m,c) (void)0
#define ledc_timer_config(x) (void)(x)
#define ledc_channel_config(x) (void)(x)
#define gpio_config(x) (void)(x)
#define uart_driver_install(...) (void)0
#define uart_param_config(a,b) (void)(b)
#define uart_read_bytes(a,b,c,d) sim_cmd(b)
#define gpio_install_isr_service(x) (void)0
#define gpio_isr_handler_add(p,f,a) (void)(f)
#define xTaskGetCurrentTaskHandle() ((void*)1)
#define xTaskNotifyGive(x) (void)(x)
#define esp_timer_create(a,b) (void)(a)
#define esp_timer_start_periodic(a,b) (void)(a)
#define esp_timer_get_time() g_us
#define ulTaskNotifyTake(a,b) plant_tick()
