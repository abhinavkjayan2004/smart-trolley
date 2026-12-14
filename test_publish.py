import paho.mqtt.client as mqtt

BROKER = "broker.hivemq.com"
PORT = 1883
TOPIC = "trolley/trolley001/scan"   # change trolley001 to your actual trolley ID
MESSAGE = "8901058022162"            # one of your real product barcodes

client = mqtt.Client()
client.connect(BROKER, PORT, 60)
client.publish(TOPIC, MESSAGE)
client.disconnect()
print(f"Published '{MESSAGE}' to topic '{TOPIC}'")