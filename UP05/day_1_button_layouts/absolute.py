import tkinter as tk

window = tk.Tk()
window.title("Позиционирование кнопки")
window.geometry("600x400")

button = tk.Button(window, text="Кнопка")
button.place(width=120, height=40)

window.mainloop()
