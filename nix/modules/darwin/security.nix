# Baseline hardening that should follow the user to every Mac.
{
  # Incoming connections: Apple-signed and Developer ID-signed apps are let
  # through, anything else asks once. Stealth mode drops pings and probes
  # instead of answering them.
  networking.applicationFirewall = {
    enable = true;
    enableStealthMode = true;
    allowSigned = true;
    allowSignedApp = true;
  };

  system.defaults.loginwindow.GuestEnabled = false;
}
