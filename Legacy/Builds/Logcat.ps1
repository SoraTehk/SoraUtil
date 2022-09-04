$adb = "C:\Program Files\Unity\Hub\Editor\2023.2.13f1\Editor\Data\PlaybackEngines\AndroidPlayer\SDK\platform-tools\adb.exe"
#$adb connect 127.0.0.1:7555
& $adb logcat -b all -c
& $adb logcat -s Unity | Out-String -Stream | Select-String -NotMatch -Pattern "\.so\)  0x0$" | Tee-Object -file "D:\Utilities\Builds\Logs\logcat.log"