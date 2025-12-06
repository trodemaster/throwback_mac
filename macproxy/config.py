# macproxy_classic Extensions Configuration
# Configure which extensions are enabled for macproxy_classic
# For more information, see: https://github.com/rdmark/macproxy_classic

# Extension enablement dictionary
# Set to True to enable, False to disable
ENABLED_EXTENSIONS = {
    # Web content extensions
    'hackaday': True,           # Hackaday articles (text-only)
    'youtube': False,           # YouTube (requires MacFlim for video encoding)
    'npr': True,                # NPR news articles
    'reddit': True,             # Reddit with comments
    'wayback': True,            # Internet Archive WayBack Machine
    'weather': False,           # Weather (US only, requires config)
    'wiby': True,               # Wiby personal websites
    'wikipedia': True,          # Wikipedia encyclopedia
}

# Weather extension configuration
# Only relevant if weather extension is enabled
WEATHER_ZIP_CODE = '10001'  # Replace with your US ZIP code

# Proxy configuration
PROXY_HOST = '0.0.0.0'
PROXY_PORT = 5001
DEBUG = False

# Browser compatibility settings
# Strips modern HTML/CSS features incompatible with vintage browsers
COMPATIBILITY_MODE = True

# Additional settings for vintage browser support
# These may need adjustment based on your specific browser
REMOVE_JAVASCRIPT = True
REMOVE_STYLESHEETS = False
STRIP_IMAGES = False

# For more information about configuration options and extensions,
# visit: https://github.com/rdmark/macproxy_classic
