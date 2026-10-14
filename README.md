# camellia 小爱终端配置

把 Redmi Note 10 5G（camellia，MT6833）配成放在客厅的小爱同学终端兼横屏时钟。

适用环境：OS2.0.5.0.VNOCNXM 移植包（system 为 Android 15），vendor 保留 MIUI 14 V14.0.2.0.TKSCNXM（Android 12），Magisk root。时钟 App 在单独的仓库 [living-room-clock](https://github.com/mouse9527/living-room-clock)。

## 小爱语音唤醒失效的原因

唤醒链路：VoiceTrigger → `com.mediatek.voicecommand` → system_server 的 `vow_bridge` → SoundTrigger HAL → `/dev/vow` → SCP（DSP）。移植包在其中两处断开，两处都要修：

1. **`vow_bridge` 没启动**。`mediatek-services.jar` 里的 `MtkSystemServerImpl` 只在音频 HAL 返回 `MTK_VOW_SUPPORT=true` 且（`MTK_VOW_AMAZON_SUPPORT=true` 或 `MTK_VOW_MAX_PDK_NUMBER>0`）时启动它，而这套 vendor 返回 `AMAZON=false`、`PDK=0`。表现为唤醒词注册卡在"等待初始化"。修法：`vow_bridge_fix` 模块把 `isVowPDKSupported()` 改成恒返回 true。
2. **SCP 固件被换掉**。移植包刷入的 SCP 只带 "OTHERS" 引擎，没有 MTK 自家的唤醒引擎，DSP 拒绝 MTK_02 模型，`/sys/class/misc/scp/scp_A_get_last_log` 里不停打印 `vow recog invalid id 77`。修法：用 fastboot 刷回官方 MIUI 14 包里的 `scp.img`。在 Android 里用 `dd` 写 `scp_*` 会被 UFS 写保护静默丢弃。

## 模块

| 模块 | 作用 | 打包方式 |
|---|---|---|
| `vow_bridge_fix` | 强制启动 `vow_bridge` | `scripts/build_vow_bridge_fix.sh`，需要设备上的原始 jar，本地生成 |
| `charge_limit` | 插电时把电量保持在 60–80%（`input_suspend`） | `scripts/build_modules.sh` / Release |
| `clock_autostart` | 开机打开时钟；空闲 3 分钟回到时钟；小爱说话或聆听时不切 | 同上 |
| `adb_wifi_keepalive` | 常驻 `adb connect <ip>:5555`，无需配对码，保留 RSA 授权 | 同上 |

## 重刷后恢复步骤

1. 刷回官方 SCP（仅当前槽位，脚本会先备份 `scp_a`、`scp_b`）：
   ```sh
   payload-dumper-go -p scp -o out miui_CAMELLIA_V14.0.2.0.TKSCNXM_3b9393dc62_13.0.zip
   scripts/flash_scp.sh out/scp.img
   ```
2. 生成并安装模块，然后重启：
   ```sh
   scripts/build_vow_bridge_fix.sh
   scripts/build_modules.sh
   scripts/install_module.sh dist/*.zip
   adb reboot
   ```
3. 安装时钟 App（MIUI 会拦 `adb install`，用 root 装）：
   ```sh
   gh release download -R mouse9527/living-room-clock -p living-room-clock.apk
   adb push living-room-clock.apk /data/local/tmp/ && adb shell su -c 'pm install -r /data/local/tmp/living-room-clock.apk'
   ```
4. 设置：
   ```sh
   adb shell settings put global stay_on_while_plugged_in 7
   adb shell settings put system time_12_24 24
   ```
5. 在小爱设置里重新录入"小爱同学"唤醒词。

## 验证

```sh
adb shell service check vow_bridge                       # found
adb shell su -c 'cat /sys/class/misc/scp/scp_A_get_last_log' | grep -c "invalid id 77"   # 0
adb shell su -c 'cat /sys/class/misc/vow/vow_GetEnterPhase3Counter'   # 喊过后会增加
```

## 不入库的东西

- `mediatek-services.jar`、`scp.img`：厂商闭源文件，按上面步骤从设备或官方包里取
- 时钟 App 的签名密钥：在 living-room-clock 仓库的 Secrets 里，本地备份另存
