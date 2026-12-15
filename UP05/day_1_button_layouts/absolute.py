import sys

from PySide6.QtWidgets import QApplication, QPushButton, QWidget


app = QApplication(sys.argv)

window = QWidget()
window.setWindowTitle("Абсолютное позиционирование")
window.resize(600, 400)

button = QPushButton("Кнопка", window)
button.resize(120, 40)

# Задание: найдите метод абсолютного позиционирования и укажите здесь
# параметры, необходимые для получения заданного положения кнопки.

window.show()
sys.exit(app.exec())
