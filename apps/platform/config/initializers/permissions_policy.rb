Rails.application.configure do
  config.permissions_policy do |policy|
    policy.camera      :none
    policy.microphone  :none
    policy.geolocation :none
    policy.usb         :none
    policy.gyroscope   :none
    policy.magnetometer :none
    policy.midi        :none
    policy.payment     :none
    policy.fullscreen  :self
    policy.autoplay    :none
  end
end
