import sys

from PySide6.QtWidgets import QApplication, QPushButton, QWidget


app = QApplication(sys.argv)

window = QWidget()
window.setWindowTitle("Вертикальный и горизонтальный layouts")
window.resize(600, 400)

button = QPushButton("Кнопка")
button.setFixedSize(120, 40)

# Задание: найдите, импортируйте и создайте QVBoxLayout и QHBoxLayout.
# Используйте вложенность и свободное растягиваемое пространство,
# чтобы получить девять требуемых положений кнопки.

window.show()
sys.exit(app.exec())
