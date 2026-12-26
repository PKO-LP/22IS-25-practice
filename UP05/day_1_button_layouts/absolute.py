import tkinter as tk

window = tk.Tk()
window.title("Позиционирование кнопки")
window.geometry("600x400")

# Оставьте активным только один блок.
# Чтобы сменить метод, закомментируйте текущий блок.
# Уберите знаки # перед строками кода в выбранном блоке.

# 1. place — добавьте параметры x и y в вызов place().
button = tk.Button(window, text="Кнопка")
button.place(width=120, height=40)

# 2. grid — измените значение sticky в строке frame.grid().
# window.rowconfigure(0, weight=1)
# window.columnconfigure(0, weight=1)
# frame = tk.Frame(window, width=120, height=40)
# frame.grid_propagate(False)
# frame.grid(row=0, column=0, sticky="", padx=16, pady=16)
# frame.rowconfigure(0, weight=1)
# frame.columnconfigure(0, weight=1)
# button = tk.Button(frame, text="Кнопка")
# button.grid(sticky="nsew")

# 3. pack — измените значение anchor в строке frame.pack().
# frame = tk.Frame(window, width=120, height=40)
# frame.pack_propagate(False)
# frame.pack(expand=True, anchor="center", padx=16, pady=16)
# button = tk.Button(frame, text="Кнопка")
# button.pack(fill="both", expand=True)

window.mainloop()
