function Get-BluetoothBattery {
    param(
        [string]$Name = '*'
    )

    [xml]$devices = (pnputil /enum-devices /connected /bus BTHENUM /properties /format xml) -join "`n"
    $key = '{104ea319-6ee2-4701-bd47-8ddbf425bbe5}[2]'

    $results = foreach ($device in $devices.PnpUtil.Device) {
        $battery = $device.SelectSingleNode(".//Property[@Key='$key']/Value")
        if ($null -eq $battery) { continue }

        $friendly = $device.SelectSingleNode(".//Property[@Key='DEVPKEY_Device_FriendlyName']/Value")
        $displayName = if ($friendly) { $friendly.InnerText } else { $device.DeviceDescription }
        if ($displayName -notlike "*$($Name.Trim('*'))*") { continue }

        [pscustomobject]@{
            Name           = $displayName -replace ' (Hands-Free( AG| HF)?|Handsfree( AG)?|Avrcp Transport|Stereo)$', ''
            BatteryPercent = [int]$battery.InnerText
            InstanceId     = $device.InstanceId
        }
    }
    $results | Sort-Object Name, BatteryPercent -Unique
}
