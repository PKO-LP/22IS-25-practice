import tkinter as tk

window = tk.Tk()
window.title("Позиционирование кнопки")
window.geometry("600x400")

button = tk.Button(window, text="Кнопка")
# Разместите кнопку через pack(). Для размера в пикселях используйте Frame.

window.mainloop()
