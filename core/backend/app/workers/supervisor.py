# Worker supervisor module
import asyncio
from typing import Callable, Dict

class TaskSupervisor:
    def __init__(self):
        self.tasks: Dict[str, asyncio.Task] = {}
    
    async def register_worker(self, name: str, func: Callable, interval: int):
        async def loop():
            while True:
                try:
                    await func()
                except Exception as e:
                    print(f'Worker {name} error: {e}')
                await asyncio.sleep(interval)
        
        self.tasks[name] = asyncio.create_task(loop())
    
    async def health_check(self):
        for name, task in self.tasks.items():
            if task.done():
                print(f'Warning: Worker {name} stopped')
