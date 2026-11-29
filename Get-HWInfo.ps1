function Get-HWInfo {
    param(
        [ValidateSet('System', 'CPU', 'GPU', 'RAM', 'Disk', 'Board', 'BIOS', 'Network', 'Monitor', 'Audio', 'Bluetooth', 'USB', 'StorageHealth', 'Battery', 'Printer', 'Camera', 'TPM', 'Virtualization', 'Firmware', 'Display', 'OS')]
        [string[]]$Category = @('System', 'CPU', 'GPU', 'RAM', 'Disk', 'Board', 'BIOS', 'Network', 'Monitor', 'Audio', 'Bluetooth', 'USB', 'StorageHealth', 'Battery', 'Printer', 'Camera', 'TPM', 'Virtualization', 'Firmware', 'Display', 'OS')
    )

    $hardware = [ordered]@{}

    foreach ($item in $Category) {
        $hardware[$item] = switch ($item) {
            System {
                Get-CimInstance Win32_ComputerSystem |
                    Select-Object Manufacturer, Model, SystemType,
                        @{ Name = 'TotalRAMGB'; Expression = { [math]::Round($_.TotalPhysicalMemory / 1GB, 1) } }
            }
            CPU {
                Get-CimInstance Win32_Processor |
                    Select-Object Name, Manufacturer, NumberOfCores, NumberOfLogicalProcessors, MaxClockSpeed
            }
            GPU {
                Get-CimInstance Win32_VideoController |
                    Select-Object Name, VideoProcessor, DriverVersion, VideoModeDescription
            }
            RAM {
                Get-CimInstance Win32_PhysicalMemory |
                    Select-Object BankLabel, Manufacturer, PartNumber, SerialNumber, Speed, ConfiguredClockSpeed,
                        @{ Name = 'CapacityGB'; Expression = { [math]::Round($_.Capacity / 1GB, 1) } }
            }
            Disk {
                Get-CimInstance Win32_DiskDrive |
                    Select-Object Model, SerialNumber, InterfaceType, MediaType,
                        @{ Name = 'SizeGB'; Expression = { [math]::Round($_.Size / 1GB, 1) } }
            }
            Board {
                Get-CimInstance Win32_BaseBoard |
                    Select-Object Manufacturer, Product, Version, SerialNumber
            }
            BIOS {
                Get-CimInstance Win32_BIOS |
                    Select-Object Manufacturer, SMBIOSBIOSVersion, ReleaseDate, SerialNumber
            }
            Network {
                Get-CimInstance Win32_NetworkAdapter -Filter 'PhysicalAdapter = TRUE' |
                    Select-Object Name, MACAddress, Speed, NetConnectionID
            }
            Monitor {
                Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorID -ErrorAction SilentlyContinue |
                    Select-Object InstanceName,
                        @{ Name = 'Name'; Expression = { -join ($_.UserFriendlyName | Where-Object { $_ -gt 0 } | ForEach-Object { [char]$_ }) } },
                        @{ Name = 'Manufacturer'; Expression = { -join ($_.ManufacturerName | Where-Object { $_ -gt 0 } | ForEach-Object { [char]$_ }) } }
            }
            Audio {
                Get-CimInstance Win32_PnPEntity -Filter "PNPClass = 'AudioEndpoint' AND Present = TRUE" |
                    Select-Object Name, PNPDeviceID, Status,
                        @{ Name = 'Direction'; Expression = {
                            switch -Wildcard ($_.PNPDeviceID) {
                                'SWD\MMDEVAPI\{0.0.0.*' { 'Output' }
                                'SWD\MMDEVAPI\{0.0.1.*' { 'Input' }
                                default { 'Unknown' }
                            }
                        } }
            }
            Bluetooth {
                Get-CimInstance Win32_PnPEntity -Filter "PNPClass = 'Bluetooth' AND Present = TRUE" |
                    Select-Object Name, Manufacturer, PNPDeviceID, Status, ConfigManagerErrorCode
            }
            USB {
                [pscustomobject]@{
                    Controllers = @(Get-CimInstance Win32_USBController | Select-Object Name, Manufacturer, PNPDeviceID, Status)
                    Devices = @(Get-CimInstance Win32_PnPEntity -Filter "PNPDeviceID LIKE 'USB%' AND Present = TRUE" |
                        Select-Object Name, Manufacturer, PNPClass, PNPDeviceID, Status)
                }
            }
            StorageHealth {
                Get-PhysicalDisk -ErrorAction SilentlyContinue | ForEach-Object {
                    $disk = $_
                    $reliability = $disk | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
                    [pscustomobject]@{
                        DeviceId = $disk.DeviceId
                        Name = $disk.FriendlyName
                        SerialNumber = $disk.SerialNumber
                        MediaType = $disk.MediaType
                        BusType = $disk.BusType
                        HealthStatus = $disk.HealthStatus
                        OperationalStatus = $disk.OperationalStatus
                        Reliability = $reliability | Select-Object Temperature, TemperatureMax, Wear, PowerOnHours,
                            ReadErrorsTotal, ReadErrorsUncorrected, WriteErrorsTotal, WriteErrorsUncorrected,
                            ReadLatencyMax, WriteLatencyMax, FlushLatencyMax
                    }
                }
            }
            Battery {
                [pscustomobject]@{
                    Summary = @(Get-CimInstance Win32_Battery | Select-Object Name, DeviceID, BatteryStatus,
                        EstimatedChargeRemaining, EstimatedRunTime, DesignVoltage, Chemistry)
                    Static = @(Get-CimInstance -Namespace root/wmi -ClassName BatteryStaticData -ErrorAction SilentlyContinue |
                        Select-Object InstanceName, DeviceName, ManufactureName, SerialNumber, DesignedCapacity)
                    FullChargeCapacity = @(Get-CimInstance -Namespace root/wmi -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue |
                        Select-Object InstanceName, FullChargedCapacity)
                    Status = @(Get-CimInstance -Namespace root/wmi -ClassName BatteryStatus -ErrorAction SilentlyContinue |
                        Select-Object InstanceName, RemainingCapacity, Voltage, ChargeRate, DischargeRate, Charging, Discharging, PowerOnline)
                }
            }
            Printer {
                Get-CimInstance Win32_Printer |
                    Select-Object Name, DriverName, PortName, Default, Network, Local, Shared, PrinterStatus, WorkOffline
            }
            Camera {
                Get-CimInstance Win32_PnPEntity -Filter "(PNPClass = 'Camera' OR PNPClass = 'Image') AND Present = TRUE" |
                    Select-Object Name, Manufacturer, PNPClass, PNPDeviceID, Status
            }
            TPM {
                Get-CimInstance -Namespace root/cimv2/security/microsofttpm -ClassName Win32_Tpm -ErrorAction SilentlyContinue |
                    Select-Object ManufacturerId, ManufacturerIdTxt, ManufacturerVersion, SpecVersion,
                        IsEnabled_InitialValue, IsActivated_InitialValue, IsOwned_InitialValue
            }
            Virtualization {
                [pscustomobject]@{
                    HypervisorPresent = (Get-CimInstance Win32_ComputerSystem).HypervisorPresent
                    Processors = @(Get-CimInstance Win32_Processor | Select-Object Name, VirtualizationFirmwareEnabled,
                        VMMonitorModeExtensions, SecondLevelAddressTranslationExtensions)
                }
            }
            Firmware {
                [pscustomobject]@{
                    Type = (Get-ComputerInfo -Property BiosFirmwareType).BiosFirmwareType
                    SecureBootEnabled = Get-ItemPropertyValue -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -Name UEFISecureBootEnabled -ErrorAction SilentlyContinue
                }
            }
            Display {
                Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Runtime.InteropServices;

public static class HWInfoDisplayNative
{
    [StructLayout(LayoutKind.Sequential)]
    public struct Luid { public uint Low; public int High; }

    [StructLayout(LayoutKind.Sequential)]
    public struct Point { public int X, Y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct Rational { public uint Numerator, Denominator; }

    [StructLayout(LayoutKind.Sequential)]
    public struct Source { public Luid Adapter; public uint Id, ModeIndex, Status; }

    [StructLayout(LayoutKind.Sequential)]
    public struct Target
    {
        public Luid Adapter;
        public uint Id, ModeIndex, Technology, Rotation, Scaling;
        public Rational Refresh;
        public uint Scanline, Available, Status;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct Path { public Source Source; public Target Target; public uint Flags; }

    [StructLayout(LayoutKind.Explicit, Size = 64)]
    public struct Mode
    {
        [FieldOffset(0)] public uint Type;
        [FieldOffset(16)] public uint Width;
        [FieldOffset(20)] public uint Height;
        [FieldOffset(28)] public int X;
        [FieldOffset(32)] public int Y;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct Header { public uint Type, Size; public Luid Adapter; public uint Id; }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct TargetName
    {
        public Header Header;
        public uint Flags, Technology;
        public ushort Manufacturer, Product;
        public uint Connector;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)] public string Name;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DevicePath;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct ColorInfo { public Header Header; public uint Flags, Encoding, BitsPerChannel; }

    [StructLayout(LayoutKind.Sequential)]
    public struct ColorInfo2 { public Header Header; public uint Flags, Encoding, BitsPerChannel, ActiveMode; }

    [DllImport("user32.dll")]
    private static extern int GetDisplayConfigBufferSizes(uint flags, out uint pathCount, out uint modeCount);

    [DllImport("user32.dll")]
    private static extern int QueryDisplayConfig(uint flags, ref uint pathCount, [Out] Path[] paths,
        ref uint modeCount, [Out] Mode[] modes, IntPtr topology);

    [DllImport("user32.dll", EntryPoint = "DisplayConfigGetDeviceInfo")]
    private static extern int GetTargetName(ref TargetName value);

    [DllImport("user32.dll", EntryPoint = "DisplayConfigGetDeviceInfo")]
    private static extern int GetColorInfo(ref ColorInfo value);

    [DllImport("user32.dll", EntryPoint = "DisplayConfigGetDeviceInfo")]
    private static extern int GetColorInfo2(ref ColorInfo2 value);

    [DllImport("user32.dll")]
    private static extern IntPtr MonitorFromPoint(Point point, uint flags);

    [DllImport("shcore.dll")]
    private static extern int GetScaleFactorForMonitor(IntPtr monitor, out int scale);

    public sealed class Display
    {
        public string Name { get; set; }
        public string DevicePath { get; set; }
        public uint? Width { get; set; }
        public uint? Height { get; set; }
        public double? RefreshRateHz { get; set; }
        public int? ScalePercent { get; set; }
        public double? EffectiveDpi { get; set; }
        public bool? HDRSupported { get; set; }
        public bool? HDREnabled { get; set; }
        public bool? AdvancedColorSupported { get; set; }
        public bool? AdvancedColorActive { get; set; }
        public uint? BitsPerColorChannel { get; set; }
        public string ColorMode { get; set; }
    }

    private static Header InfoHeader<T>(uint type, Target target)
    {
        return new Header { Type = type, Size = (uint)Marshal.SizeOf<T>(), Adapter = target.Adapter, Id = target.Id };
    }

    public static Display[] GetDisplays()
    {
        const uint activePaths = 2;
        uint pathCount, modeCount;
        int status = GetDisplayConfigBufferSizes(activePaths, out pathCount, out modeCount);
        // Non-interactive sessions and unsupported display drivers have no desktop inventory.
        if (status == 5 || status == 50 || pathCount == 0) return Array.Empty<Display>();
        if (status != 0) throw new Win32Exception(status);
        var paths = new Path[pathCount];
        var modes = new Mode[modeCount];
        status = QueryDisplayConfig(activePaths, ref pathCount, paths, ref modeCount, modes, IntPtr.Zero);
        if (status == 5 || status == 50) return Array.Empty<Display>();
        if (status != 0) throw new Win32Exception(status);

        var result = new List<Display>();
        for (int i = 0; i < pathCount; i++)
        {
            var path = paths[i];
            var display = new Display();
            var name = new TargetName { Header = InfoHeader<TargetName>(2, path.Target) };
            if (GetTargetName(ref name) == 0)
            {
                display.Name = name.Name;
                display.DevicePath = name.DevicePath;
            }
            if (path.Source.ModeIndex < modeCount && modes[path.Source.ModeIndex].Type == 1)
            {
                var mode = modes[path.Source.ModeIndex];
                display.Width = mode.Width;
                display.Height = mode.Height;
                var center = new Point { X = mode.X + (int)mode.Width / 2, Y = mode.Y + (int)mode.Height / 2 };
                int scale;
                if (GetScaleFactorForMonitor(MonitorFromPoint(center, 2), out scale) == 0)
                {
                    display.ScalePercent = scale;
                    display.EffectiveDpi = scale * 96.0 / 100.0;
                }
            }
            var refresh = path.Target.Refresh;
            if (refresh.Denominator != 0) display.RefreshRateHz = Math.Round((double)refresh.Numerator / refresh.Denominator, 3);

            // The newer API separates HDR from wide color; the legacy API does not.
            var color2 = new ColorInfo2 { Header = InfoHeader<ColorInfo2>(15, path.Target) };
            if (GetColorInfo2(ref color2) == 0)
            {
                display.HDRSupported = (color2.Flags & 16) != 0;
                display.HDREnabled = color2.ActiveMode == 2;
                display.AdvancedColorSupported = (color2.Flags & 1) != 0;
                display.AdvancedColorActive = (color2.Flags & 2) != 0;
                display.BitsPerColorChannel = color2.BitsPerChannel;
                display.ColorMode = color2.ActiveMode == 2 ? "HDR" : color2.ActiveMode == 1 ? "WCG" : "SDR";
            }
            else
            {
                var color = new ColorInfo { Header = InfoHeader<ColorInfo>(9, path.Target) };
                if (GetColorInfo(ref color) == 0)
                {
                    display.AdvancedColorSupported = (color.Flags & 1) != 0;
                    display.AdvancedColorActive = (color.Flags & 2) != 0;
                    display.BitsPerColorChannel = color.BitsPerChannel;
                }
            }
            result.Add(display);
        }
        return result.ToArray();
    }
}
'@
                [HWInfoDisplayNative]::GetDisplays()
            }
            OS {
                Get-CimInstance Win32_OperatingSystem |
                    Select-Object Caption, Version, BuildNumber, OSArchitecture, InstallDate, LastBootUpTime, OperatingSystemSKU
            }
        }
    }

    [pscustomobject]$hardware
}
