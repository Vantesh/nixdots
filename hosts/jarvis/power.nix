{ config, ... }:
{
  systemd = {
    sleep.settings.Sleep = {
      AllowHibernation = true;
      HibernateDelaySec = "1h";
    };
    services.watt.environment.WATT_CONFIG = config.environment.etc."watt.toml".source;
  };

  services = {
    # Watt replaces the power managers enabled by the Dell and desktop profiles.
    power-profiles-daemon.enable = false;
    tlp.enable = false;
    thermald.enable = false;
    watt = {
      enable = true;
      extraFlags = [ "-q" ];
      settings.rule = [
        {
          name = "hot";
          priority = 100;
          "if" = {
            is-more-than = 85.0;
            value = "$cpu-temperature";
          };
          cpu = {
            energy-performance-preference = "power";
            frequency-mhz-maximum = 2000;
            turbo = false;
          };
        }
        {
          name = "warm";
          priority = 90;
          "if" = {
            is-more-than = 78.0;
            value = "$cpu-temperature";
          };
          cpu.frequency-mhz-maximum = 3200;
        }
        {
          name = "critical-battery";
          priority = 110;
          "if".all = [
            "?discharging"
            {
              is-less-than = 0.15;
              value = "%power-supply-charge";
            }
          ];
          cpu.frequency-mhz-maximum = 1600;
        }
        {
          name = "low-battery";
          priority = 80;
          "if".all = [
            "?discharging"
            {
              is-less-than = 0.3;
              value = "%power-supply-charge";
            }
          ];
          cpu = {
            energy-performance-preference = "power";
            turbo = false;
          };
        }
        {
          name = "idle";
          priority = 70;
          "if".all = [
            {
              is-more-than = 60.0;
              value = "$cpu-idle-seconds";
            }
            {
              is-less-than = 0.2;
              value.cpu-usage-since = "10sec";
            }
          ];
          # Keep turbo available for bursts between idle polls.
          cpu.energy-performance-preference = "balance_power";
        }
        {
          name = "battery";
          priority = 60;
          "if" = "?discharging";
          cpu.energy-performance-preference = "balance_power";
        }
        {
          name = "sustained-load";
          priority = 50;
          "if".all = [
            {
              is-more-than = 0.8;
              value.cpu-usage-since = "2sec";
            }
            {
              is-less-than = 75.0;
              value = "$cpu-temperature";
            }
          ];
          cpu.energy-performance-preference = "performance";
        }
        {
          name = "balanced";
          priority = 0;
          cpu = {
            governor = "powersave";
            energy-performance-preference = "balance_performance";
            frequency-mhz-maximum = "$cpu-frequency-maximum";
            turbo = true;
          };
        }
      ];
    };
  };
}
