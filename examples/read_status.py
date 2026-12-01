"""Read one published joint status from the current robot and print its source timestamp."""
import json
import os

import rclpy
from rclpy.qos import qos_profile_sensor_data
from std_msgs.msg import String


def main():
    topic = f"/topic_arm_whole_body_and_gripper_current_joints_status_{os.environ['ROS_DOMAIN_ID']}_{os.environ['ROBOT_ID']}"
    rclpy.init()
    node = rclpy.create_node(f"dev_read_status_{os.getpid()}")
    received = rclpy.task.Future()

    def on_status(message):
        if not received.done():
            received.set_result(message.data)

    try:
        node.create_subscription(String, topic, on_status, qos_profile_sensor_data)
        rclpy.spin_until_future_complete(node, received, timeout_sec=10)
        if not received.done():
            raise SystemExit(f"No sample within 10 seconds: {topic}")
        status = json.loads(received.result())
        print(json.dumps({"topic": topic, "timestamp": status["timestamp"]}))
    finally:
        node.destroy_node()
        rclpy.shutdown()


if __name__ == "__main__":
    main()
