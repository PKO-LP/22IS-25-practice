import tkinter as tk

window = tk.Tk()
window.title("Положение надписи")
window.geometry("600x400")

# Оставьте активным только один блок.
# 1. place. Измените x и y.
label = tk.Label(window, text="Группа 22ИС-25", relief="solid")
label.place(x=40, y=60, width=180, height=40)

# 2. grid. Измените sticky в строке frame.grid().
# window.rowconfigure(0, weight=1)
# window.columnconfigure(0, weight=1)
# frame = tk.Frame(window, width=180, height=40)
# frame.grid_propagate(False)
# frame.grid(row=0, column=0, sticky="", padx=16, pady=16)
# frame.rowconfigure(0, weight=1)
# frame.columnconfigure(0, weight=1)
# label = tk.Label(frame, text="Группа 22ИС-25", relief="solid")
# label.grid(sticky="nsew")

# 3. pack. Измените anchor в строке frame.pack().
# frame = tk.Frame(window, width=180, height=40)
# frame.pack_propagate(False)
# frame.pack(expand=True, anchor="center", padx=16, pady=16)
# label = tk.Label(frame, text="Группа 22ИС-25", relief="solid")
# label.pack(fill="both", expand=True)

window.mainloop()
