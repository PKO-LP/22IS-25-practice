import sys

from PySide6.QtWidgets import QApplication, QPushButton, QWidget


app = QApplication(sys.argv)

window = QWidget()
window.setWindowTitle("Позиционирование в сетке")
window.resize(600, 400)

button = QPushButton("Кнопка")
button.setFixedSize(120, 40)

# Задание: найдите, импортируйте и создайте QGridLayout.
# Разделите свободное пространство на три строки и три столбца.
# Добавьте кнопку в требуемую ячейку и проверьте девять положений.

window.show()
sys.exit(app.exec())
